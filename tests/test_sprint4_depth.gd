extends GutTest

const FarmTileManagerScript = preload("res://scenes/farm/FarmTileManager.gd")

func before_each() -> void:
	InventoryManager.gold = 500
	InventoryManager.stamina = 270
	InventoryManager.almanac.clear()
	InventoryManager.discovered_items.clear()
	InventoryManager.set_meta("hoe_lv2", false)
	InventoryManager.set_meta("watering_lv2", false)
	TimeManager.year = 1
	TimeManager.season_index = 0
	TimeManager.day = 5

func test_rain_auto_waters_tiles_on_day_start() -> void:
	var ftm := FarmTileManagerScript.new()
	add_child_autofree(ftm)
	ftm.tiles["5,5"] = { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "days_grown": 0, "withered": false, "ready": false }
	ftm.tiles["6,5"] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }
	ftm._on_day_started(1, "spring", 6, "rain")
	assert_true(ftm.tiles["5,5"]["watered"], "Planted tile should be auto-watered on rainy dawn")
	assert_true(ftm.tiles["6,5"]["watered"], "Tilled tile should be auto-watered on rainy dawn")

func test_crop_inspect_returns_days_left_without_stamina_cost() -> void:
	var ftm := FarmTileManagerScript.new()
	add_child_autofree(ftm)
	ftm.tiles["4,4"] = { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "days_grown": 1, "withered": false, "ready": false }
	var stam_before: int = InventoryManager.stamina
	var info: String = ftm.get_tile_status_text(Vector2i(4, 4))
	assert_true(info.contains("3h lg"), "Inspect text should show remaining days (4 - 1 = 3h lg)")
	assert_true(info.contains("Belum disiram"), "Inspect text should show unwatered status")
	assert_eq(InventoryManager.stamina, stam_before, "Inspecting crop must not consume stamina")

func test_daily_foraging_spawns_and_picks_without_stamina() -> void:
	var ftm := FarmTileManagerScript.new()
	add_child_autofree(ftm)
	ftm.tiles.clear()
	ftm.spawn_daily_forageables(4)
	var forage_cells: Array[Vector2i] = []
	for k in ftm.tiles.keys():
		if str(ftm.tiles[k].get("forage_id", "")) != "":
			var parts := str(k).split(",")
			forage_cells.append(Vector2i(int(parts[0]), int(parts[1])))
	assert_eq(forage_cells.size(), 4, "Should spawn 4 daily forageables")
	var cell: Vector2i = forage_cells[0]
	assert_false(cell.x <= 2 and cell.y <= 2, "Forageable must not block player spawn/door")
	var stam_before: int = InventoryManager.stamina
	ftm._on_tile_interacted(cell, "")
	assert_eq(InventoryManager.stamina, stam_before, "Picking forageable must cost 0 stamina")
	assert_false(ftm.tiles.has("%d,%d" % [cell.x, cell.y]), "Picked forageable should be removed from map")

func test_daily_orders_generate_and_fulfill_rewards() -> void:
	InventoryManager.generate_daily_orders(0)
	assert_eq(InventoryManager.daily_orders.size(), 2, "Should generate 2 daily orders")
	var order: Dictionary = InventoryManager.daily_orders[0]
	var iid: String = str(order["item_id"])
	var req: int = int(order["required"])
	var reward_g: int = int(order["reward_gold"])
	InventoryManager.add_item(iid, req)
	var gold_before: int = InventoryManager.gold
	var ok: bool = InventoryManager.fulfill_daily_order(0)
	assert_true(ok, "Fulfilling order with required items should succeed")
	assert_eq(InventoryManager.gold, gold_before + reward_g, "Gold should increase by order reward")
	assert_true(bool(InventoryManager.daily_orders[0]["completed"]), "Order should be marked completed")

func test_almanac_and_legacy_save_fallback() -> void:
	InventoryManager.record_almanac("crop_parsnip", 3)
	assert_eq(InventoryManager.get_almanac_count("crop_parsnip"), 3, "Almanac should track harvested count")
	assert_true(InventoryManager.discovered_items.has("crop_parsnip"), "Almanac should mark item discovered")
	InventoryManager.set_meta("watering_lv2", true)
	assert_eq(InventoryManager.get_watering_can_max(), 30, "Watering Can Lv2 should have 30 capacity")

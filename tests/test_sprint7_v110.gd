extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const InteractionHandler := preload("res://scenes/main/InteractionHandler.gd")

func before_each() -> void:
	SaveManager.reset_all_managers()
	for s in [1, 2, 3]:
		SaveManager.delete_slot(s)

func after_each() -> void:
	SaveManager.reset_all_managers()
	for s in [1, 2, 3]:
		SaveManager.delete_slot(s)

func test_house_upgrade_progression_and_lv3_passout_recovery() -> void:
	assert_eq(InventoryManager.house_level, 1)
	assert_gt(int(GameData.get_item("res_wood").get("buy_price", 0)), 0, "Wood must be buyable")
	assert_gt(int(GameData.get_item("res_stone").get("buy_price", 0)), 0, "Stone must be buyable")

	InventoryManager.set_house_level(2)
	assert_eq(InventoryManager.house_level, 2)
	assert_eq(InventoryManager.max_stamina, 300)

	InventoryManager.set_house_level(3)
	assert_eq(InventoryManager.house_level, 3)
	assert_eq(InventoryManager.max_stamina, 350)

	InventoryManager.stamina = 10
	TimeManager.advance_day(true)
	assert_eq(InventoryManager.stamina, 350, "Lv3 Villa must recover 100% stamina on pass-out")

func test_cooking_no_waste_guard_and_single_active_buff() -> void:
	InventoryManager.set_house_level(2)
	InventoryManager.stamina = InventoryManager.max_stamina
	InventoryManager.add_item("food_grilled_fish", 1)
	var f_slot: int = InventoryManager.find_hotbar_slot("food_grilled_fish")
	assert_false(InventoryManager.eat_item_at(f_slot), "No-waste guard must block eating unbuffed food at full stamina")
	assert_eq(InventoryManager.count_item("food_grilled_fish"), 1, "Unconsumed dish must remain in bag")

	InventoryManager.add_item("food_berry_jam_toast", 1)
	InventoryManager.add_item("food_turnip_soup", 1)
	var toast_slot: int = InventoryManager.find_hotbar_slot("food_berry_jam_toast")
	assert_true(InventoryManager.eat_item_at(toast_slot))
	assert_true(InventoryManager.has_active_buff("speed_boost"))

	var soup_slot: int = InventoryManager.find_hotbar_slot("food_turnip_soup")
	assert_true(InventoryManager.eat_item_at(soup_slot))
	assert_false(InventoryManager.has_active_buff("speed_boost"), "New buff must replace old buff")
	assert_true(InventoryManager.has_active_buff("energy_saver"))

	# Expiry check
	var b: Dictionary = InventoryManager.get_meta("active_buff", {})
	var exp_min: int = int(b.get("expires_at_minute", 0))
	EventBus.minute_changed.emit(1, "spring", 1, exp_min + 1)
	assert_false(InventoryManager.has_active_buff("energy_saver"), "Buff must expire cleanly")

func test_mine_tiers_pickaxe_full_bag_isolation_and_modals() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	assert_not_null(main.mine_controller)
	assert_eq(main.mine_controller.get_pickaxe_damage(), 1)
	InventoryManager.set_meta("pickaxe_lv2", true)
	assert_eq(main.mine_controller.get_pickaxe_damage(), 2)
	InventoryManager.set_meta("pickaxe_lv3", true)
	assert_eq(main.mine_controller.get_pickaxe_damage(), 3)

	main.enter_mine(1)
	assert_true(main.is_in_mine())
	var pre_tiles: int = main.farm_tiles.tiles.size()
	var tap_res: String = InteractionHandler.handle_tile_tap(main, Vector2(64, 64))
	assert_eq(tap_res, "mine", "Taps inside mine must stay isolated to MineController")
	assert_eq(main.farm_tiles.tiles.size(), pre_tiles, "FarmTileManager must not be mutated while in mine")

	# Full-bag guard: fill all inventory slots
	for i in range(InventoryManager.slots.size()):
		if InventoryManager.slots[i].is_empty():
			InventoryManager.slots[i] = { "item_id": "crop_parsnip", "qty": 99, "quality": 0 }
	var keys: Array = main.mine_controller.nodes.keys()
	assert_gt(keys.size(), 0)
	var first_key: String = str(keys[0])
	var parts: PackedStringArray = first_key.split(",")
	var gpos := Vector2i(int(parts[0]), int(parts[1]))
	var hit_res: String = main.mine_controller.hit_node_at(gpos)
	assert_eq(hit_res, "bag_full", "Full-bag guard must prevent destroying node when bag is full")
	assert_true(main.mine_controller.nodes.has(first_key), "Node must remain intact when bag is full")

	# Modal locks
	main.hud.show_cooking_panel()
	assert_true(main.hud.is_modal_open(), "CookingPanel must lock modal state")
	assert_true(main.hud.handle_back_request())
	assert_false(main.hud.is_modal_open())

	main.hud.show_house_choice_modal()
	assert_true(main.hud.is_modal_open(), "House choice modal must lock modal state")
	assert_true(main.hud.handle_back_request())
	assert_false(main.hud.is_modal_open())

	main.exit_mine()
	assert_false(main.is_in_mine())

	# Autosave reload respawn outside MineSpot
	var saved: Dictionary = {
		"clock": { "year": 1, "season": "spring", "day": 2, "minute_of_day": 500 },
		"player": { "gold": 500, "stamina": 270, "max_stamina": 270, "inventory": [] },
		"farm_tiles": {},
		"player_pos": { "x": 2048.0, "y": 2048.0 },
		"mine_deepest_floor": 10
	}
	main._apply_loaded_state(saved)
	assert_lt(main.player.global_position.x, 1000.0, "Reloaded player must respawn on main farm outside MineSpot")
	assert_eq(main.max_mine_floor, 10)

func test_cozyfarm1_portability_tamper_rejection_and_zero_bleed() -> void:
	SaveManager.prepare_new_farm(1, "Kebun Portabel")
	InventoryManager.gold = 2345
	InventoryManager.set_house_level(2)
	InventoryManager.unlock_recipe("recipe_veggie_stirfry")
	assert_true(SaveManager.save_game({}, [], { "farm_name": "Kebun Portabel", "mine_deepest_floor": 10 }))

	var code: String = SaveManager.export_slot_code(1)
	assert_true(code.begins_with("COZYFARM1:"), "Exported code must use COZYFARM1 prefix")

	var preview: Dictionary = SaveManager.preview_import_code(code)
	assert_true(bool(preview.get("ok", false)), "Valid code must preview cleanly")
	assert_eq(int(preview["summary"]["house_level"]), 2)
	assert_eq(int(preview["summary"]["gold"]), 2345)

	# Tamper rejection must leave slot 2 untouched
	var tampered: String = code.substr(0, code.length() - 2) + "XX"
	var bad_res: Dictionary = SaveManager.import_slot_code(2, tampered)
	assert_false(bool(bad_res.get("ok", false)), "Tampered code must be rejected")
	assert_false(bool(SaveManager.get_slot_summary(2).get("exists", false)), "Slot 2 must remain untouched after tamper rejection")

	# Valid import into slot 2
	var ok_res: Dictionary = SaveManager.import_slot_code(2, code)
	assert_true(bool(ok_res.get("ok", false)))
	SaveManager.prepare_load_slot(2)
	var loaded: Dictionary = SaveManager.load_game(2)
	assert_false(loaded.is_empty())
	assert_eq(InventoryManager.house_level, 2)
	assert_true("recipe_veggie_stirfry" in InventoryManager.unlocked_recipes)

	# Zero bleed into slot 3
	SaveManager.prepare_new_farm(3, "Kebun Bersih")
	assert_eq(InventoryManager.house_level, 1)
	assert_eq(InventoryManager.unlocked_recipes.size(), 0)

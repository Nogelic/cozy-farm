extends GutTest

const InteractionHandler = preload("res://scenes/main/InteractionHandler.gd")

var _backup_slots: Dictionary = {}
var _backup_meta: String = ""
var _had_meta: bool = false
var _saved_active_slot: int = 1

func before_each() -> void:
	_saved_active_slot = SaveManager.active_slot
	_backup_slots.clear()
	for s in [1, 2, 3]:
		var p: String = SaveManager.get_save_path(s)
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			if f:
				_backup_slots[s] = f.get_as_text()
				f.close()
	_had_meta = FileAccess.file_exists(SaveManager.META_PATH)
	if _had_meta:
		var mf := FileAccess.open(SaveManager.META_PATH, FileAccess.READ)
		if mf:
			_backup_meta = mf.get_as_text()
			mf.close()
	_wipe_all_slots()

func after_each() -> void:
	_wipe_all_slots()
	for s in _backup_slots.keys():
		DirAccess.make_dir_recursive_absolute(SaveManager.SAVE_DIR)
		var f := FileAccess.open(SaveManager.get_save_path(int(s)), FileAccess.WRITE)
		if f:
			f.store_string(str(_backup_slots[s]))
			f.close()
	if _had_meta:
		var mf := FileAccess.open(SaveManager.META_PATH, FileAccess.WRITE)
		if mf:
			mf.store_string(_backup_meta)
			mf.close()
	SaveManager.reset_all_managers()
	SaveManager.active_slot = _saved_active_slot

func _wipe_all_slots() -> void:
	for s in [1, 2, 3]:
		SaveManager.delete_slot(s)
	for extra in [SaveManager.META_PATH, SaveManager.META_PATH + ".tmp", "user://save_slot_1.json", "user://save_slot_1.json.migrated.bak"]:
		if FileAccess.file_exists(extra):
			DirAccess.remove_absolute(extra)

func test_three_slot_isolation_and_zero_bleed() -> void:
	# 1. Start Slot 1 ("Kebun Satu") and populate custom gold, crops, inventory, livestock, day
	SaveManager.prepare_new_farm(1, "Kebun Satu")
	var main1: Node2D = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Node2D
	add_child(main1)
	await get_tree().process_frame

	InventoryManager.gold = 1234
	TimeManager.day = 3
	InventoryManager.add_item("crop_melon", 2)
	main1.farm_tiles.tiles["4,4"] = {
		"tilled": true, "watered": true, "crop_id": "crop_parsnip",
		"days_grown": 1, "withered": false, "ready": false
	}
	main1.animal_manager.add_animal("chicken", "Ciko")
	var expected_animals: int = main1.animal_manager.animals.size()
	assert_true(SaveManager.save_game(main1.farm_tiles.tiles, main1.shipping_bin.queued_items, main1._get_save_extra(), 1))
	assert_false(FileAccess.file_exists(SaveManager.get_tmp_path(1)), "Atomic rename must leave zero .tmp file")
	main1.free()

	# 2. Start New Farm in Slot 2 ("Kebun Dua") -> must reset all managers with ZERO Slot 1 bleed
	SaveManager.prepare_new_farm(2, "Kebun Dua")
	var main2: Node2D = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Node2D
	add_child(main2)
	await get_tree().process_frame

	assert_eq(InventoryManager.gold, 500, "New farm Slot 2 must start with 500g")
	assert_eq(TimeManager.day, 1, "New farm Slot 2 must start at Day 1")
	assert_eq(TimeManager.year, 1)
	assert_eq(TimeManager.season_index, 0)
	assert_eq(InventoryManager.count_item("crop_melon"), 0, "Slot 1 items must not bleed into Slot 2")
	assert_eq(InventoryManager.count_item("seed_parsnip"), 15)
	assert_eq(str(main2.farm_tiles.tiles.get("4,4", {}).get("crop_id", "")), "", "Slot 1 crops must not bleed into Slot 2")
	assert_false(bool(main2.farm_tiles.tiles.get("4,4", {}).get("tilled", false)), "Slot 1 tilled soil must not bleed into Slot 2")
	assert_eq(main2.animal_manager.animals.size(), 2, "New farm must start with 2 starter animals only")
	assert_eq(SaveManager.active_farm_name, "Kebun Dua")
	assert_false(SaveManager.tutorial_completed, "New farm must start with active Day-1 tutorial")
	assert_eq(SaveManager.tutorial_step, 1)

	# 3. Reset & reload Slot 1 -> verify intact Slot 1 data
	SaveManager.reset_all_managers(main2)
	var loaded1: Dictionary = SaveManager.load_game(1)
	assert_false(loaded1.is_empty())
	main2._apply_loaded_state(loaded1)
	assert_eq(InventoryManager.gold, 1234, "Reloaded Slot 1 must preserve gold")
	assert_eq(TimeManager.day, 3, "Reloaded Slot 1 must preserve day")
	assert_eq(InventoryManager.count_item("crop_melon"), 2, "Reloaded Slot 1 must preserve items")
	assert_eq(str(main2.farm_tiles.tiles.get("4,4", {}).get("crop_id", "")), "crop_parsnip")
	assert_eq(main2.animal_manager.animals.size(), expected_animals)
	assert_eq(SaveManager.active_farm_name, "Kebun Satu")
	main2.free()

func test_atomic_save_legacy_migration_and_delete_slot() -> void:
	# Legacy single-file v0.5.0 save on day 5 -> migrates into Slot 1 and auto-skips tutorial
	var legacy_path: String = "user://save_slot_1.json"
	var f := FileAccess.open(legacy_path, FileAccess.WRITE)
	assert_not_null(f)
	f.store_string(JSON.stringify({
		"schema_version": 2,
		"clock": { "year": 1, "season": "spring", "day": 5, "minute_of_day": 480 },
		"player": { "gold": 888, "inventory": [] },
		"animals": [{ "id": "chicken_1", "type": "chicken", "name": "Chicky" }],
		"farm_tiles": {},
		"shipping_bin": []
	}))
	f.close()

	assert_true(SaveManager.migrate_legacy_saves([legacy_path]), "Legacy save must migrate to Slot 1")
	assert_true(FileAccess.file_exists(SaveManager.get_save_path(1)), "Migrated Slot 1 file must exist")
	assert_true(FileAccess.file_exists(legacy_path + ".migrated.bak"), "Legacy file should be moved to .migrated.bak")

	var summary1: Dictionary = SaveManager.get_slot_summary(1)
	assert_true(bool(summary1.get("exists", false)))
	assert_eq(int(summary1.get("gold", 0)), 888)
	assert_eq(int(summary1.get("day", 0)), 5)
	assert_eq(int(summary1.get("livestock_count", 0)), 1)
	assert_true(bool(summary1.get("tutorial_completed", false)), "Migrated day > 1 save must auto-skip tutorial")

	var loaded: Dictionary = SaveManager.load_game(1)
	assert_false(loaded.is_empty())
	assert_eq(InventoryManager.gold, 888)
	assert_true(SaveManager.tutorial_completed, "load_game must keep tutorial_completed=true on migrated day > 1 save")

	# Delete slot removes file & metadata cleanly
	assert_true(SaveManager.delete_slot(1))
	assert_false(FileAccess.file_exists(SaveManager.get_save_path(1)))
	assert_false(bool(SaveManager.get_slot_summary(1).get("exists", false)))
	assert_false(SaveManager.has_any_save())

func test_day1_tutorial_progression_bonus_and_skip() -> void:
	SaveManager.prepare_new_farm(1, "Kebun Baru")
	var main: Node2D = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Node2D
	add_child(main)
	await get_tree().process_frame

	assert_true(main.hud._tutorial_card.visible, "Tutorial card must show on Day-1 new farm")
	assert_eq(SaveManager.tutorial_step, 1)

	# Step 1: Hoe soil + plant 1 seed
	var plot := Vector2i(4, 4)
	main.farm_tiles.tiles.erase("4,4")
	var hoe_slot: int = InventoryManager.find_hotbar_slot("tool_hoe")
	InventoryManager.set_active_slot(hoe_slot)
	InteractionHandler.interact_grid_pos(main, plot)
	assert_true(SaveManager.tutorial_tilled)
	assert_eq(SaveManager.tutorial_step, 1, "Step 1 stays active until seed is also planted")

	var seed_slot: int = InventoryManager.find_hotbar_slot("seed_parsnip")
	InventoryManager.set_active_slot(seed_slot)
	InteractionHandler.interact_grid_pos(main, plot)
	assert_true(SaveManager.tutorial_planted)
	assert_eq(SaveManager.tutorial_step, 2, "Hoe + plant must advance tutorial to Step 2")

	# Step 2: Water planted crop
	var water_slot: int = InventoryManager.find_hotbar_slot("tool_watering_can")
	InventoryManager.set_active_slot(water_slot)
	InteractionHandler.interact_grid_pos(main, plot)
	assert_eq(SaveManager.tutorial_step, 3, "Watering planted crop must advance tutorial to Step 3")

	# Step 3: Talk to Aria (or forage)
	main.npc_aria.interact()
	assert_eq(SaveManager.tutorial_step, 4, "Talking to NPC must advance tutorial to Step 4")

	# Step 4: Ship 1 item & sleep -> completes tutorial and awards +50g starter bonus
	InventoryManager.add_item("crop_parsnip", 1)
	var gold_before: int = InventoryManager.gold
	var crop_price: int = int(GameData.get_item("crop_parsnip").get("sell_price", 35))
	InventoryManager.remove_item("crop_parsnip", 1)
	EventBus.item_shipped.emit("crop_parsnip", 1, 0)
	assert_true(SaveManager.tutorial_shipped)

	EventBus.sleep_requested.emit()
	if main.hud._recap_panel and main.hud._recap_panel.visible:
		main.hud.handle_back_request()

	assert_true(SaveManager.tutorial_completed, "Shipping + sleeping must complete Step 4")
	assert_eq(InventoryManager.gold, gold_before + crop_price + 50, "Step 4 completion must award +50g starter bonus")
	assert_false(main.hud._tutorial_card.visible, "Tutorial card must hide permanently after completion")
	main.free()

	# Test Lewati skip persistence on Slot 2
	SaveManager.prepare_new_farm(2, "Kebun Skip")
	var main_skip: Node2D = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Node2D
	add_child(main_skip)
	await get_tree().process_frame
	assert_true(main_skip.hud._tutorial_card.visible)
	main_skip.hud._tutorial_skip_btn.pressed.emit()
	assert_true(SaveManager.tutorial_completed, "Lewati button must mark tutorial completed")
	assert_false(main_skip.hud._tutorial_card.visible, "Lewati button must hide tutorial card")
	main_skip.free()

	SaveManager.reset_all_managers()
	assert_false(SaveManager.load_game(2).is_empty())
	assert_true(SaveManager.tutorial_completed, "Skipped tutorial state must persist across reload")

func test_release_metadata_title_screen_and_branding_assets() -> void:
	assert_eq(str(ProjectSettings.get_setting("application/run/main_scene")), "res://scenes/ui/TitleScreen.tscn")
	assert_eq(str(ProjectSettings.get_setting("application/boot_splash/image")), "res://assets/icons/boot_splash.png")

	# Verify exact PNG dimensions and adaptive safe zone
	var expected_sizes: Dictionary = {
		"res://assets/icons/icon_main_192.png": Vector2i(192, 192),
		"res://assets/icons/icon_adaptive_fg_432.png": Vector2i(432, 432),
		"res://assets/icons/icon_adaptive_bg_432.png": Vector2i(432, 432),
		"res://assets/icons/boot_splash.png": Vector2i(480, 270)
	}
	for path in expected_sizes.keys():
		assert_true(FileAccess.file_exists(path), "Icon/splash asset must exist: %s" % path)
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		assert_not_null(img, "Image must load: %s" % path)
		var exp: Vector2i = expected_sizes[path]
		assert_eq(img.get_width(), exp.x, "Width mismatch for %s" % path)
		assert_eq(img.get_height(), exp.y, "Height mismatch for %s" % path)
		if path.ends_with("icon_adaptive_fg_432.png"):
			var safe_lo: int = int(floor(432.0 * (1.0 - 0.66) * 0.5))
			var safe_hi: int = int(ceil(432.0 * (1.0 - (1.0 - 0.66) * 0.5)))
			var min_x: int = 432
			var min_y: int = 432
			var max_x: int = -1
			var max_y: int = -1
			for y in range(432):
				for x in range(432):
					if img.get_pixel(x, y).a > 0.01:
						min_x = mini(min_x, x)
						min_y = mini(min_y, y)
						max_x = maxi(max_x, x)
						max_y = maxi(max_y, y)
			assert_gte(min_x, safe_lo, "Adaptive FG left edge must stay inside 66% safe zone")
			assert_gte(min_y, safe_lo, "Adaptive FG top edge must stay inside 66% safe zone")
			assert_lte(max_x, safe_hi, "Adaptive FG right edge must stay inside 66% safe zone")
			assert_lte(max_y, safe_hi, "Adaptive FG bottom edge must stay inside 66% safe zone")

	# Verify TitleScreen boots, disables Lanjutkan when no saves exist, handles Back & modals cleanly
	var title_scene := load("res://scenes/ui/TitleScreen.tscn") as PackedScene
	assert_not_null(title_scene)
	var title_inst := title_scene.instantiate()
	add_child(title_inst)
	await get_tree().process_frame
	assert_false(title_inst.continue_btn.disabled, "Primary CTA must be enabled when 0 saves exist")
	assert_eq(title_inst.continue_btn.text, "Mulai Kebun Baru", "Primary CTA promotes Mulai Kebun Baru when 0 saves exist")
	assert_true(title_inst.handle_back_request(), "Back on TitleScreen must show exit confirmation instead of quitting")
	assert_true(title_inst._exit_modal.visible)
	assert_true(title_inst.handle_back_request(), "Second Back must close exit confirmation")
	assert_false(title_inst._exit_modal.visible)

	# Save Slot 1 and verify Continue enables + Pilih Kebun renders 3 cards + 2-step delete works
	SaveManager.active_farm_name = "Kebun Uji"
	assert_true(SaveManager.save_game({}, [], { "farm_name": "Kebun Uji", "animals": [{ "type": "chicken" }] }, 1))
	title_inst.refresh_continue_state()
	assert_false(title_inst.continue_btn.disabled, "Lanjutkan must enable when a save exists")
	title_inst._open_slots_modal()
	assert_true(title_inst._slots_modal.visible)
	assert_eq(title_inst._slots_list.get_child_count(), 3, "Pilih Kebun must display 3 slot cards")
	title_inst._open_confirm_delete(1, "Kebun Uji")
	assert_true(title_inst._confirm_delete_modal.visible)
	var confirm_del_btn := title_inst._confirm_delete_modal.find_child("ConfirmDeleteButton", true, false) as Button
	assert_not_null(confirm_del_btn)
	confirm_del_btn.pressed.emit()
	assert_false(bool(SaveManager.get_slot_summary(1).get("exists", false)), "2-step delete must remove Slot 1")
	assert_eq(title_inst.continue_btn.text, "Mulai Kebun Baru")
	title_inst.free()

	# Verify PausePanel includes ReturnToTitleButton & TutorialCard blocks world touch-through
	SaveManager.prepare_new_farm(1, "Kebun Sentuh")
	var main_hud := (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Node2D
	add_child(main_hud)
	await get_tree().process_frame
	assert_not_null(main_hud.hud._pause_panel.find_child("ReturnToTitleButton", true, false), "PausePanel must contain Simpan & Ke Menu Utama button")
	assert_true(main_hud.hud._tutorial_card.visible)
	var skip_center: Vector2 = main_hud.hud._tutorial_skip_btn.get_global_rect().get_center()
	assert_true(main_hud.touch_controls.is_screen_pos_over_ui(skip_center), "TutorialCard/Lewati must block world touch-through")
	main_hud.free()

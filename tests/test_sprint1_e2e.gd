extends GutTest

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const InteractionHandler = preload("res://scenes/main/InteractionHandler.gd")

const TEST_SLOT: int = 97

var _saved_slot: int = 1
var _saved_year: int = 1
var _saved_season_idx: int = 0
var _saved_day: int = 1
var _saved_minute: int = 360
var _saved_weather_today: String = "sunny"
var _saved_weather_tomorrow: String = "sunny"
var _saved_paused: bool = false
var _saved_gold: int = 500
var _saved_stamina: int = 270
var _saved_max_stamina: int = 270
var _saved_mana: int = 100
var _saved_max_mana: int = 100
var _saved_active_slot: int = 0
var _saved_slots: Array[Dictionary] = []

func before_each() -> void:
	_saved_slot = SaveManager.active_slot
	_saved_year = TimeManager.year
	_saved_season_idx = TimeManager.season_index
	_saved_day = TimeManager.day
	_saved_minute = TimeManager.minute_of_day
	_saved_weather_today = TimeManager.weather_today
	_saved_weather_tomorrow = TimeManager.weather_tomorrow
	_saved_paused = TimeManager.is_paused
	_saved_gold = InventoryManager.gold
	_saved_stamina = InventoryManager.stamina
	_saved_max_stamina = InventoryManager.max_stamina
	_saved_mana = InventoryManager.mana
	_saved_max_mana = InventoryManager.max_mana
	_saved_active_slot = InventoryManager.active_slot
	_saved_slots = InventoryManager.slots.duplicate(true)

func after_each() -> void:
	_cleanup_slot(TEST_SLOT)
	SaveManager.active_slot = _saved_slot
	TimeManager.year = _saved_year
	TimeManager.season_index = _saved_season_idx
	TimeManager.day = _saved_day
	TimeManager.minute_of_day = _saved_minute
	TimeManager.weather_today = _saved_weather_today
	TimeManager.weather_tomorrow = _saved_weather_tomorrow
	TimeManager.is_paused = false
	InventoryManager.gold = _saved_gold
	InventoryManager.stamina = _saved_stamina
	InventoryManager.max_stamina = _saved_max_stamina
	InventoryManager.mana = _saved_mana
	InventoryManager.max_mana = _saved_max_mana
	InventoryManager.active_slot = _saved_active_slot
	InventoryManager.slots = _saved_slots

func _cleanup_slot(slot_idx: int) -> void:
	for path in [SaveManager.get_save_path(slot_idx), SaveManager.get_tmp_path(slot_idx), SaveManager.get_bak_path(slot_idx)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _reset_starter_inventory() -> void:
	InventoryManager.gold = 500
	InventoryManager.max_stamina = 270
	InventoryManager.stamina = 270
	InventoryManager.max_mana = 100
	InventoryManager.mana = 100
	InventoryManager.slots.resize(InventoryManager.MAX_SLOTS)
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "tool_hoe", "qty": 1, "quality": 0 }
	InventoryManager.slots[1] = { "item_id": "tool_watering_can", "qty": 1, "quality": 0 }
	InventoryManager.slots[2] = { "item_id": "tool_scythe", "qty": 1, "quality": 0 }
	InventoryManager.slots[3] = { "item_id": "tool_axe", "qty": 1, "quality": 0 }
	InventoryManager.slots[4] = { "item_id": "tool_pickaxe", "qty": 1, "quality": 0 }
	InventoryManager.slots[5] = { "item_id": "tool_rod", "qty": 1, "quality": 0 }
	InventoryManager.slots[6] = { "item_id": "seed_parsnip", "qty": 15, "quality": 0 }
	InventoryManager.set_active_slot(0)

func test_day1_e2e_farm_loop_sell_and_save_reload() -> void:
	_cleanup_slot(TEST_SLOT)
	SaveManager.active_slot = TEST_SLOT
	TimeManager.year = 1
	TimeManager.season_index = 0
	TimeManager.day = 1
	TimeManager.minute_of_day = TimeManager.START_MINUTE
	TimeManager.weather_today = "sunny"
	TimeManager.weather_tomorrow = "sunny"
	TimeManager.is_paused = false
	_reset_starter_inventory()

	var main_scene := load("res://scenes/main/Main.tscn") as PackedScene
	var main: Node2D = main_scene.instantiate() as Node2D
	add_child(main)
	await get_tree().process_frame

	var plot := Vector2i(5, 5)
	var plot_key := "5,5"

	# 1. Clear obstacle tree at (5,5) with axe, then hoe
	main.farm_tiles.tiles[plot_key] = { "tilled": false, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, "tree": true }
	InventoryManager.set_active_slot(3) # tool_axe
	InteractionHandler.interact_grid_pos(main, plot)
	assert_false(main.farm_tiles.tiles.has(plot_key), "Axe must clear tree tile")
	assert_true(InventoryManager.count_item("res_wood") >= 6, "Clearing tree must yield wood")

	InventoryManager.set_active_slot(0) # tool_hoe
	InteractionHandler.interact_grid_pos(main, plot)
	assert_true(bool(main.farm_tiles.tiles.get(plot_key, {}).get("tilled", false)), "Hoe must till cleared tile")

	# 2. Plant parsnip seed
	InventoryManager.set_active_slot(6) # seed_parsnip
	InteractionHandler.interact_grid_pos(main, plot)
	assert_eq(str(main.farm_tiles.tiles[plot_key].get("crop_id", "")), "crop_parsnip", "Must plant crop_parsnip")
	assert_eq(InventoryManager.count_item("seed_parsnip"), 14, "Planting must consume 1 seed")

	# 3. Water -> sleep loop until crop is ready
	var total_days: int = int(GameData.get_crop("crop_parsnip").get("total_days", 4))
	for d in range(total_days):
		InventoryManager.set_active_slot(1) # tool_watering_can
		InteractionHandler.interact_grid_pos(main, plot)
		assert_true(bool(main.farm_tiles.tiles[plot_key].get("watered", false)), "Watering can must water tile on day %d" % (d + 1))
		EventBus.sleep_requested.emit()
		if main.hud and main.hud._recap_panel and main.hud._recap_panel.visible:
			main.hud.handle_back_request()
		assert_eq(TimeManager.day, d + 2, "Sleep must advance day")
		if d < total_days - 1:
			assert_eq(int(main.farm_tiles.tiles[plot_key].get("days_grown", 0)), d + 1, "Watered crop must grow overnight")

	assert_true(bool(main.farm_tiles.tiles[plot_key].get("ready", false)), "Crop must be ready after %d watered days" % total_days)

	# 4. Harvest
	InventoryManager.set_active_slot(0)
	InteractionHandler.interact_grid_pos(main, plot)
	assert_eq(str(main.farm_tiles.tiles[plot_key].get("crop_id", "")), "", "Harvested non-regrow crop must clear crop_id")
	assert_true(InventoryManager.count_item("crop_parsnip") >= 1, "Harvest must add crop_parsnip to inventory")

	# 5. Sell via ShippingBin + verify overnight gold delta
	var gold_before_sell: int = InventoryManager.gold
	var parsnip_slot: int = -1
	var parsnip_quality: int = 0
	for i in range(InventoryManager.slots.size()):
		if InventoryManager.slots[i].get("item_id", "") == "crop_parsnip":
			parsnip_slot = i
			parsnip_quality = int(InventoryManager.slots[i].get("quality", 0))
			break
	assert_true(parsnip_slot >= 0)
	var base_price: int = int(GameData.get_item("crop_parsnip").get("sell_price", 35))
	var mult: float = 1.5 if parsnip_quality == 2 else (1.25 if parsnip_quality == 1 else 1.0)
	var expected_sale: int = int(floor(base_price * mult))
	assert_true(InventoryManager.remove_item_at(parsnip_slot, 1))
	EventBus.item_shipped.emit("crop_parsnip", 1, parsnip_quality)
	assert_eq(main.shipping_bin.queued_items.size(), 1)
	EventBus.sleep_requested.emit()
	if main.hud and main.hud._recap_panel and main.hud._recap_panel.visible:
		main.hud.handle_back_request()
	assert_eq(InventoryManager.gold, gold_before_sell + expected_sale, "Overnight shipping must credit exact gold delta")
	assert_true(main.shipping_bin.queued_items.is_empty(), "Shipping bin must empty overnight")

	# 6. Plant second crop, save to slot 97, mutate runtime, reload & verify persistence
	var plot2 := Vector2i(6, 5)
	main.farm_tiles.tiles.erase("6,5")
	InventoryManager.set_active_slot(0)
	InteractionHandler.interact_grid_pos(main, plot2)
	InventoryManager.set_active_slot(6)
	InteractionHandler.interact_grid_pos(main, plot2)

	var expected_gold: int = InventoryManager.gold
	var expected_day: int = TimeManager.day
	var expected_seeds: int = InventoryManager.count_item("seed_parsnip")
	assert_true(SaveManager.save_game(main.farm_tiles.tiles, main.shipping_bin.queued_items, main._get_save_extra(), TEST_SLOT))

	InventoryManager.gold = 1
	TimeManager.day = 25
	main.farm_tiles.tiles.clear()
	var loaded: Dictionary = SaveManager.load_game(TEST_SLOT)
	assert_false(loaded.is_empty())
	main._apply_loaded_state(loaded)

	assert_eq(InventoryManager.gold, expected_gold, "Reload must restore gold")
	assert_eq(TimeManager.day, expected_day, "Reload must restore day")
	assert_eq(InventoryManager.count_item("seed_parsnip"), expected_seeds, "Reload must restore remaining seeds")
	assert_eq(str(main.farm_tiles.tiles.get("6,5", {}).get("crop_id", "")), "crop_parsnip", "Reload must restore planted crop")

	main.free()

func test_back_button_modal_precedence_and_pause_toggle() -> void:
	TimeManager.is_paused = false
	var root := Node2D.new()
	add_child(root)

	var hud := (load("res://scenes/ui/HUD.tscn") as PackedScene).instantiate()
	hud.name = "HUD"
	root.add_child(hud)

	var dlg := (load("res://scenes/ui/DialogUI.tscn") as PackedScene).instantiate()
	dlg.name = "DialogUI"
	root.add_child(dlg)

	var shp := (load("res://scenes/ui/ShopUI.tscn") as PackedScene).instantiate()
	shp.name = "ShopUI"
	root.add_child(shp)

	var fish: Node = load("res://scenes/minigames/FishingMinigame.gd").new()
	fish.name = "FishingMinigame"
	root.add_child(fish)

	await get_tree().process_frame

	# Open all layers concurrently
	hud._bag_panel.visible = true
	hud._recap_panel.visible = true
	shp.call("_on_shop_requested", "seed_shop")
	dlg.call("_on_dialog_requested", "npc_aria", ["Halo"])
	fish.call("start_minigame", "fish_carp")

	assert_true(bool(fish.is_active))
	assert_true((dlg.get_node("Panel") as Control).visible)
	assert_true((shp.get_node("Panel") as Control).visible)
	assert_true(hud._recap_panel.visible)
	assert_false(hud._pause_panel.visible)

	# 1. Back closes Fishing first
	assert_true(hud.handle_back_request())
	assert_false(bool(fish.is_active), "1st back must cancel active fishing minigame")
	assert_true((dlg.get_node("Panel") as Control).visible)

	# 2. Back closes DialogUI
	assert_true(hud.handle_back_request())
	assert_false((dlg.get_node("Panel") as Control).visible, "2nd back must close DialogUI")
	assert_true((shp.get_node("Panel") as Control).visible)

	# 3. Back closes ShopUI
	assert_true(hud.handle_back_request())
	assert_false((shp.get_node("Panel") as Control).visible, "3rd back must close ShopUI")
	assert_true(hud._recap_panel.visible)

	# 4. Back closes SleepRecapPanel
	assert_true(hud.handle_back_request())
	assert_false(hud._recap_panel.visible, "4th back must close SleepRecapPanel")

	# 5. If BagPanel was reopened, back closes it before PausePanel
	hud._bag_panel.visible = true
	hud._sync_pause_state()
	assert_true(hud.handle_back_request())
	assert_false(hud._bag_panel.visible, "Back must close open BagPanel")
	assert_false(hud._pause_panel.visible)
	assert_false(TimeManager.is_paused, "Closing last modal must unpause")

	# 6. Back with no open modals toggles PausePanel ON (never quits)
	assert_true(hud.handle_back_request())
	assert_true(hud._pause_panel.visible, "Back with no modals must open PausePanel")
	assert_true(TimeManager.is_paused, "Opening PausePanel must pause game")

	# 7. Back again closes PausePanel and resumes
	assert_true(hud.handle_back_request())
	assert_false(hud._pause_panel.visible, "Back while PausePanel open must close it")
	assert_false(TimeManager.is_paused, "Closing PausePanel must resume game")

	root.free()

func test_safe_area_helper_math_and_hud_adaptation() -> void:
	# 2400x1080 landscape phone, left notch 90px, right cutout 30px, bottom gesture bar 54px -> 800x360 expanded viewport
	var margins: Dictionary = SafeAreaHelper.compute_safe_margins(Rect2i(90, 0, 2280, 1026), Vector2i(2400, 1080), Vector2(800, 360))
	assert_almost_eq(float(margins["left"]), 30.0, 0.01)
	assert_almost_eq(float(margins["top"]), 0.0, 0.01)
	assert_almost_eq(float(margins["right"]), 10.0, 0.01)
	assert_almost_eq(float(margins["bottom"]), 18.0, 0.01)

	# Full screen safe area -> 0 margins
	var zero_m: Dictionary = SafeAreaHelper.compute_safe_margins(Rect2i(0, 0, 1280, 720), Vector2i(1280, 720), Vector2(640, 360))
	assert_eq(float(zero_m["left"]), 0.0)
	assert_eq(float(zero_m["right"]), 0.0)
	assert_eq(float(zero_m["bottom"]), 0.0)

	# Headless uninitialized Rect2i(0,0,0,0) -> 0 margins
	var headless_m: Dictionary = SafeAreaHelper.compute_safe_margins(Rect2i(0, 0, 0, 0), Vector2i(1280, 720), Vector2(640, 360))
	assert_eq(float(headless_m["left"]), 0.0)
	assert_eq(float(headless_m["top"]), 0.0)

	var root := Node2D.new()
	add_child(root)
	var hud := (load("res://scenes/ui/HUD.tscn") as PackedScene).instantiate()
	var tc := (load("res://scenes/ui/TouchControls.tscn") as PackedScene).instantiate()
	var hb := (load("res://scenes/ui/HotbarUI.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	root.add_child(tc)
	root.add_child(hb)
	await get_tree().process_frame

	var test_margins := { "left": 30.0, "top": 12.0, "right": 10.0, "bottom": 18.0 }
	hud.apply_safe_area_margins(test_margins, Vector2(800, 360))
	tc.apply_safe_area_margins(test_margins)
	hb.apply_safe_area_margins(test_margins)

	assert_almost_eq(hud.top_bar.offset_left, 44.0, 0.01)
	assert_almost_eq(hud.top_bar.offset_top, 18.0, 0.01)
	assert_almost_eq(hud.top_bar.offset_right, -24.0, 0.01)
	assert_almost_eq(hud._minimap_panel.position.x, 710.0, 0.01)
	assert_almost_eq(hud._harvest_all_btn.position.x, 696.0, 0.01)
	assert_almost_eq(tc.safe_area_ctrl.offset_left, 30.0, 0.01)
	assert_almost_eq(tc.safe_area_ctrl.offset_bottom, -18.0, 0.01)
	assert_almost_eq(hb.container.offset_bottom, -24.0, 0.01)

	root.free()

func test_touch_controls_tap_to_walk_interact_zero_bleed_and_lifecycle() -> void:
	_cleanup_slot(TEST_SLOT)
	SaveManager.active_slot = TEST_SLOT
	TimeManager.is_paused = false
	_reset_starter_inventory()

	var main_scene := load("res://scenes/main/Main.tscn") as PackedScene
	var main: Node2D = main_scene.instantiate() as Node2D
	add_child(main)
	await get_tree().process_frame

	var tc: CanvasLayer = main.touch_controls
	var hud: CanvasLayer = main.hud
	var hb: CanvasLayer = main.get_node("HotbarUI") as CanvasLayer
	var player: CharacterBody2D = main.player
	var ft: Node2D = main.farm_tiles

	player.global_position = Vector2.ZERO
	ft.tiles.clear()
	InventoryManager.set_active_slot(0) # tool_hoe

	# 1. Zero touch-through / input bleed over HUD buttons, Hotbar, ActionButton, and Modals
	var top_btn_center: Vector2 = hud.top_bar.get_global_rect().get_center()
	assert_true(tc.is_screen_pos_over_ui(top_btn_center), "TopBar must block world touches")
	var hb_center: Vector2 = (hb.get_node("HotbarContainer") as Control).get_global_rect().get_center()
	assert_true(tc.is_screen_pos_over_ui(hb_center), "HotbarContainer must block world touches")
	var act_center: Vector2 = tc.action_btn.get_global_rect().get_center()
	assert_true(tc.is_screen_pos_over_ui(act_center), "ActionButton must block world touches")

	var touch_hb_down := InputEventScreenTouch.new()
	touch_hb_down.index = 0
	touch_hb_down.pressed = true
	touch_hb_down.position = hb_center
	tc._unhandled_input(touch_hb_down)
	var touch_hb_up := InputEventScreenTouch.new()
	touch_hb_up.index = 0
	touch_hb_up.pressed = false
	touch_hb_up.position = hb_center
	tc._unhandled_input(touch_hb_up)
	assert_false(player.is_tap_moving(), "Tapping Hotbar must not trigger tap-to-walk")
	assert_false(tc.joystick_base.visible, "Tapping Hotbar must not trigger joystick")

	# Open Bag modal -> world touch must be blocked
	hud._bag_panel.visible = true
	hud._sync_pause_state()
	assert_true(tc.is_ui_blocking_world())
	var open_world_screen: Vector2 = main.get_canvas_transform() * Vector2(24, 8)
	var touch_modal_down := InputEventScreenTouch.new()
	touch_modal_down.index = 0
	touch_modal_down.pressed = true
	touch_modal_down.position = open_world_screen
	tc._unhandled_input(touch_modal_down)
	assert_false(player.is_tap_moving(), "Touches while modal is open must be blocked")
	hud._close_all_panels()
	hud._sync_pause_state()

	# 2. Tap adjacent tile (1,0) -> immediate hoe
	var tile10_screen: Vector2 = main.get_canvas_transform() * Vector2(24, 8)
	var t_adj_down := InputEventScreenTouch.new()
	t_adj_down.index = 1
	t_adj_down.pressed = true
	t_adj_down.position = tile10_screen
	tc._unhandled_input(t_adj_down)
	var t_adj_up := InputEventScreenTouch.new()
	t_adj_up.index = 1
	t_adj_up.pressed = false
	t_adj_up.position = tile10_screen
	tc._unhandled_input(t_adj_up)
	assert_true(bool(ft.tiles.get("1,0", {}).get("tilled", false)), "Tapping adjacent tile with hoe must till it")

	# 3. Tap far empty grass -> walk there WITHOUT hoeing grass
	var far_grass_world := Vector2(160, 8)
	var far_grass_screen: Vector2 = main.get_canvas_transform() * far_grass_world
	var t_walk_down := InputEventScreenTouch.new()
	t_walk_down.index = 2
	t_walk_down.pressed = true
	t_walk_down.position = far_grass_screen
	tc._unhandled_input(t_walk_down)
	var t_walk_up := InputEventScreenTouch.new()
	t_walk_up.index = 2
	t_walk_up.pressed = false
	t_walk_up.position = far_grass_screen
	tc._unhandled_input(t_walk_up)
	assert_true(player.is_tap_moving(), "Tapping far empty grass must start tap-to-walk")
	for _step in range(180):
		if not player.is_tap_moving():
			break
		player._physics_process(1.0 / 60.0)
	assert_false(player.is_tap_moving(), "Player must arrive at tap destination")
	assert_true(player.global_position.distance_to(far_grass_world) <= 6.0)
	assert_false(ft.tiles.has("10,0"), "Walking to far empty grass must not accidentally hoe it")

	# 4. Tap tilled tile (1,0) from far away with seed_parsnip -> walk & plant on arrival
	InventoryManager.set_active_slot(6) # seed_parsnip
	var tile10_screen_now: Vector2 = main.get_canvas_transform() * Vector2(24, 8)
	var t_plant_down := InputEventScreenTouch.new()
	t_plant_down.index = 3
	t_plant_down.pressed = true
	t_plant_down.position = tile10_screen_now
	tc._unhandled_input(t_plant_down)
	var t_plant_up := InputEventScreenTouch.new()
	t_plant_up.index = 3
	t_plant_up.pressed = false
	t_plant_up.position = tile10_screen_now
	tc._unhandled_input(t_plant_up)
	assert_true(player.is_tap_moving(), "Tapping far tilled tile must start tap-walk-to-interact")
	for _step in range(180):
		if not player.is_tap_moving():
			break
		player._physics_process(1.0 / 60.0)
	assert_eq(str(ft.tiles["1,0"].get("crop_id", "")), "crop_parsnip", "Player must plant parsnip upon arriving at tapped tilled tile")

	# 5. Lifecycle sanity: pause/save on APPLICATION_PAUSED, resume on APPLICATION_RESUMED, back opens PausePanel
	main._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_true(TimeManager.is_paused, "APPLICATION_PAUSED must pause game time")
	assert_true(FileAccess.file_exists(SaveManager.get_save_path(TEST_SLOT)), "APPLICATION_PAUSED must trigger auto-save")
	main._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_false(TimeManager.is_paused, "APPLICATION_RESUMED must restore unpaused state when no modal open")
	main._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(hud._pause_panel.visible, "WM_GO_BACK_REQUEST must toggle PausePanel instead of quitting")
	assert_true(TimeManager.is_paused)

	main.free()

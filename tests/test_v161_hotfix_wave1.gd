extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const HUD_SCENE := preload("res://scenes/ui/HUD.tscn")
const HOTBAR_SCENE := preload("res://scenes/ui/HotbarUI.tscn")
const TITLE_SCENE := preload("res://scenes/ui/TitleScreen.tscn")
const FARM_SCRIPT := preload("res://scenes/farm/FarmTileManager.gd")
const FARM_RENDERER := preload("res://scenes/farm/FarmTileRenderer.gd")
const INTERACTION_HANDLER := preload("res://scenes/main/InteractionHandler.gd")
const TREE_PANEL_SCRIPT := preload("res://scenes/ui/panels/TreePanel.gd")
const COOKING_PANEL_SCRIPT := preload("res://scenes/ui/panels/CookingPanel.gd")
const ELEVATOR_PANEL_SCRIPT := preload("res://scenes/ui/panels/MineElevatorPanel.gd")
const CATALOG_PANEL_SCRIPT := preload("res://scenes/ui/panels/CatalogPanel.gd")
const NOTICE_PANEL_SCRIPT := preload("res://scenes/ui/panels/NoticeBoardPanel.gd")
const SHIPPING_PANEL_SCRIPT := preload("res://scenes/ui/panels/ShippingBinPanel.gd")
const RECAP_PANEL_SCRIPT := preload("res://scenes/ui/panels/SleepRecapPanel.gd")
const BAG_PANEL_SCRIPT := preload("res://scenes/ui/panels/BagPanel.gd")
const CRAFT_PANEL_SCRIPT := preload("res://scenes/ui/panels/CraftPanel.gd")
const SAVE_PANEL_SCRIPT := preload("res://scenes/ui/panels/SavePanel.gd")
const HEART_PANEL_SCRIPT := preload("res://scenes/ui/panels/HeartEventPanel.gd")
const DIALOG_SCENE := preload("res://scenes/ui/DialogUI.tscn")
const SHOP_SCENE := preload("res://scenes/ui/ShopUI.tscn")
const MAGIC_CHANTS_SCRIPT := preload("res://scenes/ui/MagicChants.gd")

func before_each() -> void:
	SaveManager.reset_all_managers()
	TimeManager.is_paused = false
	AudioManager.set_mine_context(false)

func after_each() -> void:
	for s in [1, 2, 3]:
		SaveManager.delete_slot(s)
	SaveManager.reset_all_managers()
	TimeManager.is_paused = false
	AudioManager.set_mine_context(false)

func _encode_cozyfarm1(payload: Dictionary) -> String:
	var json_bytes: PackedByteArray = JSON.stringify(payload).to_utf8_buffer()
	var gz: PackedByteArray = json_bytes.compress(FileAccess.COMPRESSION_GZIP)
	var b64: String = Marshalls.raw_to_base64(gz)
	var chk: String = b64.sha256_text().substr(0, 8)
	return "COZYFARM1:%s:%s" % [chk, b64]

func test_b01_hud_topbar_hbox_parenting_and_non_overlapping_rects() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame

	var top_bar: Control = hud.get_node("TopBar") as Control
	var top_hbox: HBoxContainer = hud.get_node("TopBar/TopBarHBox") as HBoxContainer
	assert_not_null(top_bar)
	assert_not_null(top_hbox)

	var buttons: Array[Button] = [
		hud.get("_mute_btn") as Button,
		hud.get("_bag_btn") as Button,
		hud.get("_craft_btn") as Button,
		hud.get("_catalog_btn") as Button,
		hud.get("_tree_btn") as Button,
		hud.get("_save_btn") as Button,
		hud.get("_cal_btn") as Button,
	]
	var prev_right: float = -1.0
	for btn in buttons:
		assert_not_null(btn)
		assert_eq(btn.get_parent(), top_hbox, "All 7 dynamic top-bar buttons must belong to TopBarHBox")
		var r: Rect2 = btn.get_rect()
		assert_gt(r.size.x, 0.0, "TopBar button must have positive laid-out width")
		if prev_right >= 0.0:
			assert_gte(r.position.x, prev_right - 0.5, "TopBar buttons must be laid out side-by-side without stacking")
		prev_right = r.position.x + r.size.x

	assert_lt(top_bar.get_combined_minimum_size().x, 616.0, "TopBar combined min width must fit < 616px")
	TimeManager.season_index = 3
	TimeManager.day = 25
	hud.call("_on_minute_changed", 1, "winter", 25, 360)
	assert_lt(top_bar.get_combined_minimum_size().x, 616.0, "TopBar combined min width on Winter Star must fit < 616px")

func test_b02_wood_vs_parchment_contrast_and_woodlabel_assignments() -> void:
	var wood_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/panel_wood_9slice.png"))
	var parch_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/panel_parchment_9slice.png"))
	assert_not_null(wood_img, "panel_wood_9slice.png must load")
	assert_not_null(parch_img, "panel_parchment_9slice.png must load")
	var wood_c: Color = wood_img.get_pixel(12, 12)
	var parch_c: Color = parch_img.get_pixel(12, 12)
	assert_lt(wood_c.get_luminance(), 0.25, "panel_wood_9slice.png interior must be dark wood")
	assert_gt(parch_c.get_luminance(), 0.80, "panel_parchment_9slice.png interior must remain cream parchment")

	# Verify WoodLabel is applied across dark-wood panels
	var dlg := DIALOG_SCENE.instantiate()
	add_child_autofree(dlg)
	await get_tree().process_frame
	assert_eq(dlg.name_label.theme_type_variation, &"WoodLabel", "DialogUI NameLabel must use WoodLabel")
	assert_eq(dlg.text_label.theme_type_variation, &"WoodLabel", "DialogUI TextLabel must use WoodLabel")

	var shop := SHOP_SCENE.instantiate()
	add_child_autofree(shop)
	await get_tree().process_frame
	var shop_title := shop.get_node("Panel/VBox/Title") as Label
	assert_eq(shop_title.theme_type_variation, &"WoodLabel", "ShopUI Title must use WoodLabel")

	var bag: PanelContainer = BAG_PANEL_SCRIPT.new()
	add_child_autofree(bag)
	var craft: PanelContainer = CRAFT_PANEL_SCRIPT.new()
	add_child_autofree(craft)
	var save_p: PanelContainer = SAVE_PANEL_SCRIPT.new()
	add_child_autofree(save_p)
	var cat: PanelContainer = CATALOG_PANEL_SCRIPT.new()
	add_child_autofree(cat)
	var cook: PanelContainer = COOKING_PANEL_SCRIPT.new()
	add_child_autofree(cook)
	var notice: PanelContainer = NOTICE_PANEL_SCRIPT.new()
	add_child_autofree(notice)
	var ship: PanelContainer = SHIPPING_PANEL_SCRIPT.new()
	add_child_autofree(ship)
	var recap: PanelContainer = RECAP_PANEL_SCRIPT.new()
	add_child_autofree(recap)
	var heart: PanelContainer = HEART_PANEL_SCRIPT.new()
	add_child_autofree(heart)
	await get_tree().process_frame
	bag.rebuild()
	craft.rebuild()
	save_p.rebuild()
	cat.rebuild()
	cook.rebuild()
	notice.rebuild()
	recap.show_recap(0, [])
	assert_eq((bag.get("_list") as VBoxContainer).get_child(0).theme_type_variation, &"WoodLabel")
	assert_eq((craft.get("_list") as VBoxContainer).get_child(0).theme_type_variation, &"WoodLabel")
	assert_eq((recap.get("_list") as VBoxContainer).get_child(0).theme_type_variation, &"WoodLabel")
	assert_eq((heart.get("_story_lbl") as Label).theme_type_variation, &"WoodLabel")

func test_b06_pause_panel_scroll_height_fit_and_safe_area_callers() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame

	var pause_panel: PanelContainer = hud.get("_pause_panel") as PanelContainer
	assert_not_null(pause_panel)
	var scroll := pause_panel.find_child("PauseScroll", true, false) as ScrollContainer
	assert_not_null(scroll, "PausePanel must wrap content inside ScrollContainer")
	assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)
	assert_eq(scroll.scroll_deadzone, 12)
	var title_lbl := pause_panel.find_child("PauseTitleLabel", true, false) as Label
	assert_not_null(title_lbl)
	assert_eq(title_lbl.theme_type_variation, &"WoodLabel", "PausePanel title must use light WoodLabel contrast")

	var margins := { "left": 24.0, "top": 12.0, "right": 12.0, "bottom": 10.0 }
	hud.apply_safe_area_margins(margins, Vector2(640.0, 360.0))
	var panel_h: float = pause_panel.offset_bottom - pause_panel.offset_top
	assert_lte(panel_h, 260.0, "PausePanel height must stay <= 260px on 360px viewport")
	assert_lte(pause_panel.custom_minimum_size.y, 260.0, "PausePanel min height must stay <= 260px")
	var expected_shift_x: float = (24.0 - 12.0) * 0.5
	var actual_center_x: float = (pause_panel.offset_left + pause_panel.offset_right) * 0.5
	assert_almost_eq(actual_center_x, expected_shift_x, 0.5, "PausePanel must be safe-area centered")

	# Verify callers passing explicit vp_size do not error
	hud.show_house_choice_modal()
	var cook: PanelContainer = COOKING_PANEL_SCRIPT.new()
	add_child_autofree(cook)
	var elev: PanelContainer = ELEVATOR_PANEL_SCRIPT.new()
	add_child_autofree(elev)
	await get_tree().process_frame
	cook.open_kitchen()
	elev.open_floors(15, 1, func(_fl: int): pass)
	assert_true(cook.visible)
	assert_true(elev.visible)

func test_b03_ancient_tree_mine_deepest_floor_e2e_without_mock() -> void:
	# Fresh state must start with mine_deepest_floor == 0
	assert_eq(int(InventoryManager.get_meta("mine_deepest_floor", 0)), 0, "New farm must start with mine_deepest_floor == 0")

	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	# Enter floor 15 through real gameplay path (no mocked InventoryManager.set_meta)
	main.enter_mine(15)
	assert_eq(int(InventoryManager.get_meta("mine_deepest_floor", 0)), 15, "enter_mine(15) must sync InventoryManager mine_deepest_floor")

	# Persist to slot 2, reset all managers, reload, and verify sync survives
	InventoryManager.house_level = 3
	InventoryManager.gold = 6000
	InventoryManager.add_item("artisan_berry_jam", 1)
	InventoryManager.add_item("artisan_aged_cheese", 1)
	InventoryManager.add_item("gem_emerald", 1)
	assert_true(SaveManager.save_game(main.farm_tiles.tiles, main.shipping_bin.queued_items, main._get_save_extra(), 2))

	SaveManager.reset_all_managers(main)
	assert_eq(int(InventoryManager.get_meta("mine_deepest_floor", 0)), 0, "reset_all_managers must clear mine_deepest_floor")

	var loaded: Dictionary = SaveManager.load_game(2)
	assert_false(loaded.is_empty())
	assert_eq(int(InventoryManager.get_meta("mine_deepest_floor", 0)), 15, "SaveManager.load_game must restore mine_deepest_floor")
	main._apply_loaded_state(loaded)

	var tree_panel: PanelContainer = TREE_PANEL_SCRIPT.new()
	add_child_autofree(tree_panel)
	await get_tree().process_frame
	var res: Dictionary = tree_panel.try_restore_ancient_tree()
	assert_true(bool(res.get("ok", false)), "Ancient Tree restoration must succeed end-to-end without mocking set_meta")
	assert_true(InventoryManager.ancient_tree_restored)

func test_b04_almanac_100_excludes_trophy_and_b10_can_fit_items_guard() -> void:
	# Discover EVERY non-trophy item (specifically NOT trophy_ancient_tree)
	var collectible_count: int = 0
	for iid in GameData.items.keys():
		var item_def: Dictionary = GameData.items[iid]
		if str(item_def.get("category", "")) == "trophy":
			continue
		InventoryManager.record_almanac(iid, 1)
		collectible_count += 1
	assert_false(InventoryManager.discovered_items.has("trophy_ancient_tree"), "Test must NOT pre-discover trophy_ancient_tree")

	var prog: Dictionary = InventoryManager.get_almanac_progress()
	assert_eq(int(prog.get("total", 0)), collectible_count, "Almanac total must exclude trophy category")
	assert_eq(int(prog.get("discovered", 0)), collectible_count)
	assert_eq(int(prog.get("pct", 0)), 100, "Almanac must reach 100% without owning trophy_ancient_tree")

	# B-10 case 1: bag full of STARRED seed_strawberry (quality 1) must reject unstarred reward
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = { "item_id": "seed_strawberry", "qty": 1, "quality": 1 }
	assert_false(InventoryManager.can_fit_items([{ "id": "seed_strawberry", "qty": 3 }]), "Starred stack must not satisfy unstarred reward")
	var gold_before: int = InventoryManager.gold
	var starred_res: Dictionary = InventoryManager.claim_almanac_milestone("25")
	assert_false(bool(starred_res.get("ok", false)), "Claim must fail when only starred stacks exist and bag is full")
	assert_eq(str(starred_res.get("reason", "")), "bag_full")
	assert_false("25" in InventoryManager.claimed_almanac_rewards, "Failed claim must not permanently mark milestone claimed")
	assert_eq(InventoryManager.gold, gold_before, "Failed claim must not award gold")

	# B-10 case 2: bag full of MAXED unstarred stacks (qty == stack_max) must reject reward
	var smax: int = int(GameData.get_item("seed_strawberry").get("stack_max", 99))
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = { "item_id": "seed_strawberry", "qty": smax, "quality": 0 }
	assert_false(InventoryManager.can_fit_items([{ "id": "seed_strawberry", "qty": 3 }]), "Full stack at stack_max must not accept more items")
	var full_stack_res: Dictionary = InventoryManager.claim_almanac_milestone("25")
	assert_false(bool(full_stack_res.get("ok", false)))
	assert_false("25" in InventoryManager.claimed_almanac_rewards)

	# B-10 case 3: 75% milestone needs 2 distinct machine slots — 1 empty slot must reject!
	InventoryManager.slots[0] = {}
	assert_false(InventoryManager.can_fit_items([
		{ "id": "artisan_preserves_jar", "qty": 1 },
		{ "id": "artisan_cheese_press", "qty": 1 }
	]), "Two new distinct items must require 2 empty slots")

	# Free 1 slot -> claim 100% milestone succeeds and grants trophy_ancient_tree
	var res100: Dictionary = InventoryManager.claim_almanac_milestone("100")
	assert_true(bool(res100.get("ok", false)), "100% milestone must be claimable without Catch-22 deadlock")
	assert_eq(InventoryManager.count_item("trophy_ancient_tree"), 1)

func test_b07_minimap_resolves_ysortroot_player_and_all_5_landmarks() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var minimap: PanelContainer = main.hud.get("_minimap_panel") as PanelContainer
	assert_not_null(minimap)
	var player_ref: Node = minimap.get("_player") as Node
	assert_not_null(player_ref, "MinimapPanel must resolve YSortRoot/Player")
	assert_eq(player_ref, main.player)

	var found_landmarks: Array[String] = []
	var bg: ColorRect = minimap.get("_bg") as ColorRect
	assert_not_null(bg)
	for child in bg.get_children():
		if child.has_meta("landmark"):
			found_landmarks.append(str(child.get_meta("landmark")))
	for expected in ["Bed", "ShopCounter", "PondSpot", "CoopSpot", "MineSpot"]:
		assert_true(expected in found_landmarks, "MinimapPanel must resolve landmark: %s" % expected)

func test_b08_farm_card_exporter_reads_live_farm_animals_and_mine_floor() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	SaveManager.active_farm_name = "Kebun Nusantara"
	main.enter_mine(12)
	main.animal_manager.add_animal("chicken", "Piko")

	var data: Dictionary = FarmCardExporter.collect_card_data()
	assert_eq(str(data.get("farm_name", "")), "Kebun Nusantara", "FarmCardExporter must read real active farm name")
	assert_eq(int(data.get("animals_count", -1)), main.animal_manager.animals.size(), "FarmCardExporter must read live AnimalManager count")
	assert_gte(int(data.get("animals_count", 0)), 3)
	assert_eq(int(data.get("mine_floor", 0)), 12, "FarmCardExporter must read synced mine_deepest_floor")

func test_b09_mine_exit_on_forest_return_slot_load_and_titlescreen() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	# 1. Forest Return exits mine cleanly & clears mine BGM context
	main.enter_mine(5)
	assert_true(main.mine_controller.active, "Mine should be active after enter_mine")
	assert_true(bool(AudioManager.get("_in_mine")), "AudioManager should be in mine context")
	InventoryManager.mana = 100
	var chants := MAGIC_CHANTS_SCRIPT.new()
	main.hud.add_child(chants)
	chants.cast_forest_return()
	assert_false(main.mine_controller.active, "Forest Return must exit mine cleanly")
	assert_false(bool(AudioManager.get("_in_mine")), "Forest Return must clear mine BGM context")
	assert_lt(main.player.global_position.distance_to(main.bed.global_position), 40.0, "Forest Return must warp player to Bed")

	# 2. SaveManager.reset_all_managers (used by SavePanel slot-load) exits mine cleanly
	main.enter_mine(6)
	assert_true(main.mine_controller.active)
	SaveManager.reset_all_managers(main)
	assert_false(main.mine_controller.active, "Slot load reset must exit mine cleanly")
	assert_false(bool(AudioManager.get("_in_mine")), "Slot load reset must clear mine BGM context")

	# 3. TitleScreen._ready() clears mine BGM context
	AudioManager.set_mine_context(true)
	assert_true(bool(AudioManager.get("_in_mine")))
	var title := TITLE_SCENE.instantiate()
	add_child_autofree(title)
	await get_tree().process_frame
	assert_false(bool(AudioManager.get("_in_mine")), "TitleScreen must clear mine BGM context on ready")

func test_b11_audio_manager_cancel_bgm_fade_resets_volume_db() -> void:
	var bgm_player: AudioStreamPlayer = AudioManager.get("_bgm_player") as AudioStreamPlayer
	assert_not_null(bgm_player)
	bgm_player.volume_db = -30.0
	AudioManager.cancel_bgm_fade()
	assert_almost_eq(bgm_player.volume_db, 0.0, 0.001, "cancel_bgm_fade must reset _bgm_player.volume_db to 0.0")

func test_b12_lv2_cursor_offsets_match_facing_direction() -> void:
	var horiz_down: Array[Vector2i] = FARM_RENDERER.get_lv2_area_offsets(Vector2.DOWN)
	var horiz_up: Array[Vector2i] = FARM_RENDERER.get_lv2_area_offsets(Vector2.UP)
	var vert_left: Array[Vector2i] = FARM_RENDERER.get_lv2_area_offsets(Vector2.LEFT)
	var vert_right: Array[Vector2i] = FARM_RENDERER.get_lv2_area_offsets(Vector2.RIGHT)

	assert_eq(horiz_down, [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)], "DOWN facing must preview horizontal 3 tiles")
	assert_eq(horiz_up, [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)], "UP facing must preview horizontal 3 tiles")
	assert_eq(vert_left, [Vector2i(0, -1), Vector2i.ZERO, Vector2i(0, 1)], "LEFT facing must preview vertical 3 tiles")
	assert_eq(vert_right, [Vector2i(0, -1), Vector2i.ZERO, Vector2i(0, 1)], "RIGHT facing must preview vertical 3 tiles")
	assert_eq(vert_left, FARM_SCRIPT.get_lv2_area_offsets(Vector2.LEFT), "Cursor preview must match FarmTileManager Lv2 execution")

func test_b17_energy_saver_buff_reduces_farm_fishing_coop_stamina() -> void:
	var ft: Node2D = FARM_SCRIPT.new()
	add_child_autofree(ft)
	await get_tree().process_frame
	ft.reset_state(false)

	InventoryManager.set_meta("active_buff", { "type": "energy_saver", "label": "Hemat Stamina", "duration": 180 })
	InventoryManager.stamina = 100
	InventoryManager.water_charge = 10

	# Hoe normally costs 2 -> with energy_saver costs 1
	ft._on_tile_interacted(Vector2i(2, 2), "tool_hoe")
	assert_eq(InventoryManager.stamina, 99, "energy_saver must cut hoe stamina from 2 to 1")

	# Watering normally costs 2 -> with energy_saver costs 1
	ft._on_tile_interacted(Vector2i(2, 2), "tool_watering_can")
	assert_eq(InventoryManager.stamina, 98, "energy_saver must cut watering stamina from 2 to 1")

	# Axe tree chop normally costs 3 -> with energy_saver costs ceil(1.5) = 2
	ft.tiles["3,3"] = { "tilled": false, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, "tree": true }
	ft._on_tile_interacted(Vector2i(3, 3), "tool_axe")
	assert_eq(InventoryManager.stamina, 96, "energy_saver must cut axe stamina from 3 to 2")

	# Fishing normally costs 8 -> with energy_saver costs 4; Coop care normally costs 2 -> costs 1
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame
	InventoryManager.set_meta("active_buff", { "type": "energy_saver", "label": "Hemat Stamina", "duration": 180 })
	InventoryManager.stamina = 100
	InventoryManager.set_active_slot(5) # tool_rod
	INTERACTION_HANDLER._handle_pond(main)
	assert_eq(InventoryManager.stamina, 96, "energy_saver must cut fishing stamina from 8 to 4")
	if main.fishing_logic and main.fishing_logic.has_method("cancel_minigame"):
		main.fishing_logic.cancel_minigame()

	InventoryManager.stamina = 100
	InventoryManager.set_active_slot(0)
	INTERACTION_HANDLER._handle_coop(main)
	assert_eq(InventoryManager.stamina, 99, "energy_saver must cut coop stamina from 2 to 1")

func test_b18_zero_dangling_eventbus_connections_on_teardown() -> void:
	var watched_signals: Array[StringName] = [
		&"active_hotbar_changed",
		&"water_charge_changed",
		&"inventory_updated",
		&"day_started",
		&"minute_changed",
		&"buff_changed",
		&"tutorial_updated",
		&"tile_interacted",
	]
	var baseline: Dictionary = {}
	for sig in watched_signals:
		baseline[sig] = EventBus.get_signal_connection_list(sig).size()

	var holder := Node2D.new()
	add_child(holder)
	var hud: CanvasLayer = HUD_SCENE.instantiate() as CanvasLayer
	var hotbar: CanvasLayer = HOTBAR_SCENE.instantiate() as CanvasLayer
	var ft: Node2D = FARM_SCRIPT.new()
	holder.add_child(hud)
	holder.add_child(hotbar)
	holder.add_child(ft)
	await get_tree().process_frame

	assert_gt(EventBus.get_signal_connection_list(&"active_hotbar_changed").size(), int(baseline[&"active_hotbar_changed"]), "Scenes should connect to EventBus while alive")

	holder.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	for sig in watched_signals:
		assert_eq(EventBus.get_signal_connection_list(sig).size(), int(baseline[sig]), "Signal %s must have 0 dangling connections after teardown" % str(sig))

func test_security_b04_sanitize_farm_name_bidi_c1_zw_fs_chars() -> void:
	var rlo := String.chr(0x202E)
	var lri := String.chr(0x2066)
	var alm := String.chr(0x061C)
	var zwsp := String.chr(0x200B)
	var bom := String.chr(0xFEFF)
	var shy := String.chr(0x00AD)
	var c1 := String.chr(0x0085)

	var hostile: String = rlo + lri + alm + zwsp + bom + shy + c1 + "Kebun/\\:*?\"<>|Aman"
	var cleaned: String = SaveManager.sanitize_farm_name(hostile)
	assert_eq(cleaned, "KebunAman", "sanitize_farm_name must strip RLO, Bidi, C1, ZWSP, BOM, SHY, and FS reserved chars")

	var only_bad: String = rlo + zwsp + c1 + "/\\:*?\"<>|[]"
	assert_eq(SaveManager.sanitize_farm_name(only_bad), "Kebun Cozy", "Empty-after-strip must fallback to 'Kebun Cozy'")
	assert_eq(FarmCardExporter._sanitize_text(only_bad), "Kebun Cozy", "FarmCardExporter._sanitize_text must delegate to SaveManager.sanitize_farm_name")

	# Enforced in prepare_new_farm & save_game & _extract_summary_from_save
	SaveManager.prepare_new_farm(1, rlo + "Sawah/Bad:Name")
	assert_eq(SaveManager.active_farm_name, "SawahBadName", "prepare_new_farm must enforce sanitize_farm_name")
	assert_true(SaveManager.save_game({}, [], { "farm_name": c1 + "Ladang*Safe?" }, 1))
	assert_eq(SaveManager.active_farm_name, "LadangSafe", "save_game must enforce sanitize_farm_name")
	var summary: Dictionary = SaveManager.get_slot_summary(1)
	assert_eq(str(summary.get("farm_name", "")), "LadangSafe", "Slot summary must expose sanitized farm_name")

func test_security_b05_import_dos_bounds_buff_schema_and_fest_allowlist() -> void:
	# 1. Oversized > 131072-char payload rejected immediately before hash/decode
	var huge: String = "COZYFARM1:00000000:" + "A".repeat(131100)
	var res_huge: Dictionary = SaveManager.preview_import_code(huge)
	assert_false(bool(res_huge.get("ok", true)), "Payload > 131072 chars must be rejected immediately")

	# 2. Collection upper bounds enforced on import (animals > 32, machines > 512)
	var too_many_animals: Array = []
	for i in range(40):
		too_many_animals.append({ "type": "chicken", "name": "C%d" % i })
	var bad_animals_code := _encode_cozyfarm1({
		"clock": { "year": 1, "season": "spring", "day": 1 },
		"player": { "gold": 100 },
		"farm_tiles": {},
		"animals": too_many_animals
	})
	assert_false(bool(SaveManager.import_slot_code(2, bad_animals_code).get("ok", true)), "Import with >32 animals must be rejected")

	var too_many_machines: Dictionary = {}
	for i in range(520):
		too_many_machines["%d,0" % i] = { "machine_id": "artisan_preserves_jar" }
	var bad_machines_code := _encode_cozyfarm1({
		"clock": { "year": 1, "season": "spring", "day": 1 },
		"player": { "gold": 100 },
		"farm_tiles": {},
		"machines": too_many_machines
	})
	assert_false(bool(SaveManager.import_slot_code(2, bad_machines_code).get("ok", true)), "Import with >512 machines must be rejected")

	# 3. Tightened upgrade allowlist rejects fest_other while allowing fest_gift_/fest_contest_/fest_talk_
	assert_false(SaveManager._is_allowed_upgrade_key("fest_other"), "fest_other must be rejected to prevent cross-slot meta leak")
	assert_true(SaveManager._is_allowed_upgrade_key("fest_gift_spring"), "fest_gift_* must be allowed")
	assert_true(SaveManager._is_allowed_upgrade_key("fest_contest_y1"), "fest_contest_* must be allowed")
	assert_true(SaveManager._is_allowed_upgrade_key("fest_talk_aria"), "fest_talk_* must be allowed")

	# 4. Malformed active_buff & fest_other stripped during import_slot_code + load_game
	var buff_and_fest_code := _encode_cozyfarm1({
		"clock": { "year": 1, "season": "spring", "day": 2 },
		"player": {
			"gold": 250,
			"active_buff": { "type": "evil_godmode", "label": "Hack", "inject": 999 },
			"upgrades": {
				"fest_other": true,
				"fest_gift_spring": true,
				"active_buff": { "type": "mining", "label": "+Mining", "duration": 180, "evil_field": "drop_me" }
			}
		},
		"farm_tiles": {}
	})
	assert_true(bool(SaveManager.import_slot_code(2, buff_and_fest_code).get("ok", false)))
	assert_false(SaveManager.load_game(2).is_empty())
	assert_false(InventoryManager.has_meta("fest_other"), "fest_other must never enter InventoryManager meta")
	assert_true(bool(InventoryManager.get_meta("fest_gift_spring", false)), "fest_gift_spring must be preserved")
	var loaded_buff: Dictionary = InventoryManager.get_meta("active_buff", {})
	assert_eq(str(loaded_buff.get("type", "")), "mining", "Valid active_buff must survive sanitization")
	assert_false(loaded_buff.has("evil_field"), "Arbitrary keys inside active_buff must be stripped")

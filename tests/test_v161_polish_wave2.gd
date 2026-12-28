extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const TITLE_SCENE := preload("res://scenes/ui/TitleScreen.tscn")
const HUD_SCENE := preload("res://scenes/ui/HUD.tscn")
const HOTBAR_SCENE := preload("res://scenes/ui/HotbarUI.tscn")
const TOUCH_SCENE := preload("res://scenes/ui/TouchControls.tscn")
const SHOP_SCENE := preload("res://scenes/ui/ShopUI.tscn")
const PLAYER_SCENE := preload("res://scenes/player/Player.tscn")
const INTERACTION_HANDLER := preload("res://scenes/main/InteractionHandler.gd")
const FARM_SCRIPT := preload("res://scenes/farm/FarmTileManager.gd")
const MINE_CTRL_SCRIPT := preload("res://scenes/mine/MineController.gd")
const FISHING_SCRIPT := preload("res://scenes/minigames/FishingMinigame.gd")
const COZY_THEME := preload("res://scenes/ui/CozyTheme.gd")
const BAG_PANEL_SCRIPT := preload("res://scenes/ui/panels/BagPanel.gd")
const COOKING_PANEL_SCRIPT := preload("res://scenes/ui/panels/CookingPanel.gd")
const CRAFT_PANEL_SCRIPT := preload("res://scenes/ui/panels/CraftPanel.gd")
const CATALOG_PANEL_SCRIPT := preload("res://scenes/ui/panels/CatalogPanel.gd")
const HEART_PANEL_SCRIPT := preload("res://scenes/ui/panels/HeartEventPanel.gd")
const ELEVATOR_PANEL_SCRIPT := preload("res://scenes/ui/panels/MineElevatorPanel.gd")
const NOTICE_PANEL_SCRIPT := preload("res://scenes/ui/panels/NoticeBoardPanel.gd")
const SHIPPING_PANEL_SCRIPT := preload("res://scenes/ui/panels/ShippingBinPanel.gd")
const RECAP_PANEL_SCRIPT := preload("res://scenes/ui/panels/SleepRecapPanel.gd")
const TREE_PANEL_SCRIPT := preload("res://scenes/ui/panels/TreePanel.gd")
const SAVE_PANEL_SCRIPT := preload("res://scenes/ui/panels/SavePanel.gd")

var _orig_settings: Dictionary = {}

func before_each() -> void:
	_orig_settings = SaveManager.load_settings()
	SaveManager.reset_all_managers()
	TimeManager.is_paused = false
	AudioManager.set_mine_context(false)
	AudioManager.set_screen_juice_enabled(true)

func after_each() -> void:
	for s in [1, 2, 3]:
		SaveManager.delete_slot(s)
	SaveManager.reset_all_managers()
	TimeManager.is_paused = false
	AudioManager.set_mine_context(false)
	AudioManager.set_screen_juice_enabled(true)
	if not _orig_settings.is_empty():
		SaveManager.save_settings(_orig_settings)
		AudioManager.load_audio_settings()

func _count_point_lights(node: Node) -> int:
	var c: int = 1 if node is PointLight2D else 0
	for ch in node.get_children():
		c += _count_point_lights(ch)
	return c

func _find_all_scroll_containers(node: Node, out: Array[ScrollContainer]) -> void:
	if node is ScrollContainer:
		out.append(node as ScrollContainer)
	for ch in node.get_children():
		_find_all_scroll_containers(ch, out)

func test_step1_titlescreen_save_reactive_diorama_framing_and_1tap_ftue() -> void:
	# Ensure zero saves -> 1-tap "Mulai Kebun Baru" opens NewFarmModal directly (skipping SlotsModal)
	for s in [1, 2, 3]:
		SaveManager.delete_slot(s)
	var ts := TITLE_SCENE.instantiate()
	add_child_autofree(ts)
	await get_tree().process_frame

	assert_eq(_count_point_lights(ts), 0, "TitleScreen must have 0 PointLight2D")
	for cname in ["Cloud1", "Cloud2", "Cloud3"]:
		var cl: Node = ts.get_node_or_null("VistaLayer/" + cname)
		assert_true(cl is TextureRect, "%s must be pixel-art TextureRect (not ColorRect)" % cname)
		assert_eq((cl as TextureRect).texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "%s must use TEXTURE_FILTER_NEAREST" % cname)

	# ChimneySmokeParticles must be child of VistaHouse
	var vista_house := ts.get_node_or_null("VistaLayer/VistaHouse")
	assert_not_null(vista_house)
	assert_not_null(vista_house.get_node_or_null("ChimneySmokeParticles"), "ChimneySmokeParticles must be reparented under VistaHouse")

	# 1-tap new game shortcut
	assert_false(SaveManager.has_any_save())
	ts.continue_btn.pressed.emit()
	assert_true(ts._new_farm_modal.visible, "Clicking Mulai Kebun Baru with no saves must open NewFarmModal directly")
	assert_false(ts._slots_modal.visible, "SlotsModal must be skipped on 1-tap new farm")
	assert_true(ts.handle_back_request())
	assert_false(ts._new_farm_modal.visible)
	assert_false(ts._slots_modal.visible, "Back from 1-tap NewFarmModal should return to title, not SlotsModal")

	# Save-reactive season tint & Ancient Tree bloom
	ts.apply_save_reactive_diorama({ "season": "spring", "ancient_tree_restored": false })
	var spring_mod: Color = ts.backdrop_vista.modulate
	assert_false(ts.active_ancient_tree_bloom)
	ts.apply_save_reactive_diorama({ "season": "fall", "ancient_tree_restored": true })
	var fall_mod: Color = ts.backdrop_vista.modulate
	assert_ne(spring_mod, fall_mod, "Fall diorama tint must differ from Spring")
	assert_true(ts.active_ancient_tree_bloom, "Ancient Tree bloom must activate when ancient_tree_restored=true")
	assert_true(ts._ancient_tree_bloom_particles.visible, "AncientTreeBloomParticles must be visible")
	assert_eq(_count_point_lights(ts), 0, "Ancient Tree bloom must still use 0 PointLight2D")

	ts.apply_save_reactive_diorama({ "season": "winter", "ancient_tree_restored": false })
	assert_ne(ts.backdrop_vista.modulate, fall_mod, "Winter diorama tint must differ from Fall")
	assert_false(ts._ancient_tree_bloom_particles.visible, "AncientTreeBloomParticles must hide when not restored")

	# 20:9 (800x360) and 4:3 (640x480) framing checks
	ts.apply_safe_area_margins({ "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }, Vector2(800.0, 360.0))
	assert_almost_eq(ts.leaf_particles.emission_rect_extents.x, 400.0, 1.0, "LeafParticles must span 20:9 viewport width")
	assert_almost_eq(ts.backdrop_particles.emission_rect_extents.x, 400.0, 1.0, "FireflyParticles must span 20:9 viewport width")
	assert_almost_eq(ts.vista_chicken.position.y, 286.0, 1.0)

	ts.apply_safe_area_margins({ "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }, Vector2(640.0, 480.0))
	assert_almost_eq(ts.vista_chicken.position.y, 406.0, 1.0, "VistaChicken must stay grounded at 4:3 height")
	assert_almost_eq(ts.vista_cow.position.y, 388.0, 1.0, "VistaCow must stay grounded at 4:3 height")

	# Touch target sizes on TitleScreen primary buttons
	assert_gte(ts.continue_btn.custom_minimum_size.y, 40.0)
	assert_gte(ts.select_farm_btn.custom_minimum_size.y, 40.0)
	assert_gte(ts.settings_btn.custom_minimum_size.y, 40.0)
	assert_gte(ts.about_btn.custom_minimum_size.y, 40.0)
	assert_gte(ts.quit_btn.custom_minimum_size.y, 40.0)

func test_step2_player_collider_camera_bump_and_touch_controls() -> void:
	var pl := PLAYER_SCENE.instantiate() as CharacterBody2D
	add_child_autofree(pl)
	await get_tree().process_frame

	var cs := pl.get_node("CollisionShape2D") as CollisionShape2D
	assert_true(cs.shape is CircleShape2D, "Player collider must be CircleShape2D for smooth corner-sliding")
	assert_almost_eq((cs.shape as CircleShape2D).radius, 5.5, 0.01, "Player CircleShape2D radius must be 5.5")

	var cam := pl.get_node("Camera2D") as Camera2D
	assert_eq(cam.zoom, Vector2(2.0, 2.0), "Player Camera2D zoom must be integer Vector2(2.0, 2.0)")

	# play_action_bump tracks _bump_tween and resets sprite x & y on pause/stop
	pl.facing_dir = Vector2.RIGHT
	pl.play_action_bump()
	var first_tw: Variant = pl.get("_bump_tween")
	assert_not_null(first_tw, "play_action_bump must track _bump_tween")
	pl.play_action_bump()
	TimeManager.is_paused = true
	pl._physics_process(0.016)
	assert_eq(pl.sprite.position, Vector2(0.0, -8.0), "Paused/idle player must reset sprite X=0 and rest Y=-8")
	TimeManager.is_paused = false

	# TouchControls focus_mode & centered pivot bounce & label flash tween
	var tc := TOUCH_SCENE.instantiate()
	add_child_autofree(tc)
	await get_tree().process_frame
	assert_eq(tc.action_btn.focus_mode, Control.FOCUS_NONE, "ActionButton must have FOCUS_NONE")
	tc._bounce_action_button()
	assert_almost_eq(tc.action_btn.pivot_offset.x, tc.action_btn.size.x * 0.5, 0.5, "ActionButton pivot X must be centered")
	assert_almost_eq(tc.action_btn.pivot_offset.y, tc.action_btn.size.y * 0.5, 0.5, "ActionButton pivot Y must be centered")
	tc.set_action_label("Cangkul")
	assert_not_null(tc.get("_label_flash_tween"), "set_action_label must track _label_flash_tween")
	tc.set_action_label("Siram")
	assert_not_null(tc.get("_label_flash_tween"))

func test_step2_fishing_multitouch_pause_and_bag_confirm_reset() -> void:
	var fish_host := CanvasLayer.new()
	add_child_autofree(fish_host)
	var fish := FISHING_SCRIPT.new()
	fish_host.add_child(fish)
	await get_tree().process_frame

	fish.start_minigame("fish_carp")
	assert_true(fish.is_active)

	# Finger 0 down -> holding true; Finger 1 down -> holding true; Finger 1 up -> STILL holding true!
	var t0_down := InputEventScreenTouch.new()
	t0_down.index = 0
	t0_down.pressed = true
	fish._input(t0_down)
	assert_true(fish._is_holding)

	var t1_down := InputEventScreenTouch.new()
	t1_down.index = 1
	t1_down.pressed = true
	fish._input(t1_down)
	assert_true(fish._is_holding)

	var t1_up := InputEventScreenTouch.new()
	t1_up.index = 1
	t1_up.pressed = false
	fish._input(t1_up)
	assert_true(fish._is_holding, "Lifting second finger must NOT cancel holding while first finger is still down")

	# Focus out resets hold state and pauses _process
	fish._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(fish._is_holding, "Focus out must reset fishing hold state")
	var bar_y_before: float = fish.bar_y
	fish._process(0.05)
	assert_eq(fish.bar_y, bar_y_before, "Fishing _process must stay frozen while app is backgrounded/focus-out")
	fish._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	fish.cancel_minigame()

	# BagPanel confirm dialog hides and clears _pending_sell when BagPanel is hidden
	var bag: PanelContainer = BAG_PANEL_SCRIPT.new()
	add_child_autofree(bag)
	await get_tree().process_frame
	bag.visible = true
	InventoryManager.slots[6] = { "item_id": "gem_ruby", "qty": 1, "quality": 0 }
	bag.rebuild()
	bag._sell_from_slot(6, "gem_ruby", 0, 99, false, false)
	assert_true((bag.get("_confirm_panel") as Control).visible, "High-value item must open sell confirmation")
	assert_false((bag.get("_pending_sell") as Dictionary).is_empty())
	bag.visible = false
	assert_false((bag.get("_confirm_panel") as Control).visible, "Hiding BagPanel must close _confirm_panel")
	assert_true((bag.get("_pending_sell") as Dictionary).is_empty(), "Hiding BagPanel must clear _pending_sell")

func test_step2_audio_zero_vibrate_screen_juice_limiter_and_voice_stealing() -> void:
	# 1. Verify 0 Input.vibrate_handheld calls in AudioManager.gd
	var am_src: String = FileAccess.get_file_as_string("res://autoload/AudioManager.gd")
	assert_false(am_src.contains("vibrate_handheld"), "AudioManager.gd must contain ZERO Input.vibrate_handheld calls")

	# 2. screen_juice_enabled persistence & backward-compatible legacy haptics_enabled load
	AudioManager.set_screen_juice_enabled(false)
	AudioManager.save_audio_settings()
	var saved_cfg: Dictionary = SaveManager.load_settings()
	assert_true(saved_cfg.has("screen_juice_enabled"), "settings.json must persist screen_juice_enabled")
	assert_false(bool(saved_cfg.get("screen_juice_enabled", true)))
	AudioManager.screen_juice_enabled = true
	AudioManager.load_audio_settings()
	assert_false(AudioManager.screen_juice_enabled, "load_audio_settings must restore screen_juice_enabled=false")

	# Legacy fallback when only haptics_enabled exists
	SaveManager.save_settings({ "haptics_enabled": false })
	AudioManager.screen_juice_enabled = true
	AudioManager.load_audio_settings()
	assert_false(AudioManager.screen_juice_enabled, "Legacy haptics_enabled must remain backward-compatible")
	AudioManager.set_screen_juice_enabled(true)
	AudioManager.save_audio_settings()

	# SavePanel displays "Efek Dinamis: On/Off"
	var sp: PanelContainer = SAVE_PANEL_SCRIPT.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	var juice_btn: Button = sp.get("_haptic_btn") as Button
	assert_eq(juice_btn.text, "Efek Dinamis: On")
	AudioManager.set_screen_juice_enabled(false)
	assert_eq(juice_btn.text, "Efek Dinamis: Off")
	AudioManager.set_screen_juice_enabled(true)

	# 3. AudioEffectLimiter attached to SFX bus (and no duplicates on repeated _ensure_audio_buses)
	AudioManager._ensure_audio_buses()
	var sfx_idx: int = AudioServer.get_bus_index(AudioManager.BUS_SFX)
	assert_gte(sfx_idx, 0, "SFX audio bus must exist")
	var limiter_count: int = 0
	for ei in range(AudioServer.get_bus_effect_count(sfx_idx)):
		if AudioServer.get_bus_effect(sfx_idx, ei) is AudioEffectLimiter:
			limiter_count += 1
	assert_eq(limiter_count, 1, "SFX bus must have exactly 1 AudioEffectLimiter attached")

	# 4. Oldest-voice stealing when > MAX_SFX_PLAYERS (8) play back-to-back
	AudioManager._sfx_play_seq = 0
	for i in range(AudioManager._sfx_last_seq.size()):
		AudioManager._sfx_last_seq[i] = 0
	var picks: Array[int] = []
	for _k in range(10):
		picks.append(AudioManager.select_sfx_player_index(true))
	assert_eq(picks.size(), 10)
	assert_eq(picks[0], 0)
	assert_eq(picks[7], 7)
	assert_eq(picks[8], 0, "9th back-to-back SFX must steal oldest voice (index 0)")
	assert_eq(picks[9], 1, "10th back-to-back SFX must steal next oldest voice (index 1)")

func test_step3_touch_scroll_empty_states_hotbar_and_hud_layout() -> void:
	# Verify CozyTheme.configure_touch_scroll across all panels
	var panels: Array[Node] = [
		SHOP_SCENE.instantiate(),
		BAG_PANEL_SCRIPT.new(),
		COOKING_PANEL_SCRIPT.new(),
		CRAFT_PANEL_SCRIPT.new(),
		CATALOG_PANEL_SCRIPT.new(),
		HEART_PANEL_SCRIPT.new(),
		ELEVATOR_PANEL_SCRIPT.new(),
		NOTICE_PANEL_SCRIPT.new(),
		SHIPPING_PANEL_SCRIPT.new(),
		RECAP_PANEL_SCRIPT.new(),
		TREE_PANEL_SCRIPT.new(),
		HUD_SCENE.instantiate(),
		TITLE_SCENE.instantiate(),
	]
	for p in panels:
		add_child_autofree(p)
	await get_tree().process_frame

	# Trigger SleepRecapPanel scroll creation & HUD festival panel scroll creation
	var recap: PanelContainer = panels[9] as PanelContainer
	recap.show_recap(35, [{ "name": "Parsnip", "qty": 1, "subtotal": 35 }])
	var hud: CanvasLayer = panels[11] as CanvasLayer
	hud.show_festival_modal()

	var total_scrolls: int = 0
	for p in panels:
		var scrolls: Array[ScrollContainer] = []
		_find_all_scroll_containers(p, scrolls)
		assert_gt(scrolls.size(), 0, "%s must contain configured ScrollContainer(s)" % p.name)
		for sc in scrolls:
			total_scrolls += 1
			assert_eq(sc.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "%s scroll must disable horizontal scroll" % p.name)
			assert_eq(sc.scroll_deadzone, 12, "%s scroll must set scroll_deadzone = 12" % p.name)
	assert_gte(total_scrolls, 13, "At least 13 ScrollContainers must be configured with touch scroll ergonomics")

	# BagPanel & ShippingBinPanel warm empty states
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = {}
	var bag: PanelContainer = panels[1] as PanelContainer
	bag.rebuild()
	var bag_empty: Label = bag.find_child("EmptyStateLabel", true, false) as Label
	assert_not_null(bag_empty, "BagPanel must display warm EmptyStateLabel when empty")
	assert_true(bag_empty.text.contains("kosong"), "BagPanel empty state must be warm Indonesian")

	var ship: PanelContainer = panels[8] as PanelContainer
	ship.rebuild()
	var ship_empty: Label = ship.find_child("EmptyStateLabel", true, false) as Label
	assert_not_null(ship_empty, "ShippingBinPanel must display warm EmptyStateLabel when empty")
	assert_true(ship_empty.text.contains("Kotak kirim kosong"), "ShippingBinPanel empty state must be warm Indonesian")

	# HUD TopBar, ChantBar, Audio button, and non-overlapping TileInfoLabel vs ToastPill
	assert_eq(hud._mute_btn.text, "Audio: ON")
	assert_gte(hud._mute_btn.custom_minimum_size.y, 34.0)
	assert_gte(hud._rain_btn.custom_minimum_size.y, 34.0)
	assert_lt(hud.top_bar.get_combined_minimum_size().x, 616.0, "TopBar must still fit < 616px with 34px buttons")
	hud.apply_safe_area_margins({ "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }, Vector2(640.0, 360.0))
	var toast_panel: Control = hud._quest_toast.get("_toast_panel") as Control
	var tile_lbl: Label = hud._tile_info_label
	assert_gt(tile_lbl.position.y, toast_panel.position.y + toast_panel.custom_minimum_size.y + 4.0, "_tile_info_label must NEVER overlap ToastPill")

	# HotbarUI slots >= 40x40 and left/right safe-area margins honored
	var hb := HOTBAR_SCENE.instantiate()
	add_child_autofree(hb)
	await get_tree().process_frame
	for btn in hb._buttons:
		assert_gte(btn.custom_minimum_size.x, 40.0, "Hotbar slot width must be >= 40px")
		assert_gte(btn.custom_minimum_size.y, 40.0, "Hotbar slot height must be >= 40px")
	hb.apply_safe_area_margins({ "left": 48.0, "top": 0.0, "right": 0.0, "bottom": 12.0 })
	var hb_left_px: float = 320.0 + hb.container.offset_left
	assert_gte(hb_left_px, 47.5, "HotbarContainer must honor left display-cutout safe margin")

func test_step3_greenhouse_unlock_pasang_labels_and_npc_heart_event_priority() -> void:
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	# 1. craft_sprinkler & craft_scarecrow show "Pasang" context label
	main.player.global_position = Vector2(0, 0)
	main.player.facing_dir = Vector2.DOWN
	InventoryManager.slots[0] = { "item_id": "craft_sprinkler", "qty": 1, "quality": 0 }
	InventoryManager.set_active_slot(0)
	assert_eq(INTERACTION_HANDLER.get_context_action_label(main), "Pasang", "craft_sprinkler must show Pasang label")
	InventoryManager.slots[0] = { "item_id": "craft_scarecrow", "qty": 1, "quality": 0 }
	assert_eq(INTERACTION_HANDLER.get_context_action_label(main), "Pasang", "craft_scarecrow must show Pasang label")

	# 2. ancient_tree_restored unlocks cross-season seed planting & shop buying
	TimeManager.season_index = 3 # winter
	InventoryManager.ancient_tree_restored = false
	InventoryManager.gold = 500
	var shop: CanvasLayer = main.get_node("ShopUI") as CanvasLayer
	shop._buy_item("seed_melon", 50, 1, false)
	assert_eq(InventoryManager.count_item("seed_melon"), 0, "Off-season seed buy blocked before Ancient Tree restored")

	InventoryManager.ancient_tree_restored = true
	shop._buy_item("seed_melon", 50, 1, false)
	assert_eq(InventoryManager.count_item("seed_melon"), 1, "ancient_tree_restored=true must unlock cross-season seed buying")

	var slot_m: int = InventoryManager.find_hotbar_slot("seed_melon")
	if slot_m < 0:
		InventoryManager.slots[6] = { "item_id": "seed_melon", "qty": 1, "quality": 0 }
		slot_m = 6
	InventoryManager.set_active_slot(slot_m)
	main.farm_tiles.reset_state(false)
	main.farm_tiles.tiles["2,2"] = { "tilled": true, "watered": true, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }
	main.farm_tiles._on_tile_interacted(Vector2i(2, 2), "seed_melon")
	assert_eq(str(main.farm_tiles.tiles["2,2"].get("crop_id", "")), "crop_melon", "ancient_tree_restored=true must unlock cross-season planting")

	# 3. Heart Event priority over held gift + explicit gift confirmation prevents accidental auto-gift
	InventoryManager.slots[7] = { "item_id": "crop_strawberry", "qty": 2, "quality": 0 }
	InventoryManager.set_active_slot(7)
	FriendshipManager.add_points("npc_aria", 500) # 2 hearts -> aria_2 event eligible
	main.npc_aria.interact()
	assert_true(main.hud._heart_event_panel.visible, "Eligible Heart Event must trigger BEFORE gift handling even when holding strawberry")
	assert_eq(InventoryManager.count_item("crop_strawberry"), 2, "Held strawberry must NOT be consumed when Heart Event triggers")
	main.hud.handle_back_request()

	# Mark aria_2 seen -> interacting while holding strawberry must show gift prompt (NOT instantly consume)
	FriendshipManager.mark_heart_event_seen("aria_2")
	main.npc_aria.interact()
	assert_true(main.hud._npc_gift_modal.visible, "Holding giftable item must open explicit gift confirmation modal")
	assert_eq(InventoryManager.count_item("crop_strawberry"), 2, "Strawberry must NOT be consumed before player confirms gift")
	# Confirm gift via button -> consumes 1 strawberry & marks gifted today
	main.hud._npc_gift_give_btn.pressed.emit()
	assert_eq(InventoryManager.count_item("crop_strawberry"), 1, "Confirming gift must consume 1 strawberry")
	assert_true(FriendshipManager.has_gifted_today("npc_aria"))

func test_step4_economy_invariants_artisan_scaling_mine_tilemap_and_ima_adpcm() -> void:
	# 1. Zero buy/sell item arbitrage loops
	for iid in GameData.items.keys():
		var idef: Dictionary = GameData.items[iid]
		var bp: int = int(idef.get("buy_price", 0))
		var sp: int = int(idef.get("sell_price", 0))
		if bp > 0:
			assert_lt(sp, bp, "Item %s must not have buy/sell arbitrage (sell %d >= buy %d)" % [str(iid), sp, bp])

	# 2. Zero arbitrage & zero energy-losing cooked recipes
	for rec in GameData.recipes:
		var out_id: String = str(rec.get("output_item_id", ""))
		var out_qty: int = int(rec.get("output_qty", 1))
		var out_def: Dictionary = GameData.get_item(out_id)
		var out_sell: int = int(out_def.get("sell_price", 0)) * out_qty
		var out_energy: int = int(out_def.get("energy_restore", 0)) * out_qty
		var raw_sell: int = 0
		var raw_buy: int = 0
		var raw_energy: int = 0
		var all_buyable: bool = true
		for ing in rec.get("ingredients", []):
			var idef: Dictionary = GameData.get_item(str(ing["item_id"]))
			var iq: int = int(ing["qty"])
			raw_sell += int(idef.get("sell_price", 0)) * iq
			if bool(idef.get("edible", false)):
				raw_energy += int(idef.get("energy_restore", 0)) * iq
			var ib: int = int(idef.get("buy_price", 0))
			if ib <= 0:
				all_buyable = false
			else:
				raw_buy += ib * iq
		if all_buyable:
			assert_lte(out_sell, raw_buy, "Recipe %s must not create buy->craft arbitrage" % str(rec.get("id", "")))
		if str(rec.get("type", "")) == "cooking":
			assert_gte(out_sell, raw_sell, "Cooking recipe %s must not lose gold" % str(rec.get("id", "")))
			assert_gt(out_energy, raw_energy, "Cooking recipe %s must restore strictly more energy (%d > %d)" % [str(rec.get("id", "")), out_energy, raw_energy])

	# 3. Artisan output sell value scaling strictly profitable for ★/★★ inputs
	for pair in [
		["artisan_berry_jam", "crop_melon", 1],
		["artisan_berry_jam", "crop_melon", 2],
		["artisan_pickles", "crop_pumpkin", 1],
		["artisan_pickles", "crop_pumpkin", 2],
		["artisan_golden_cheese", "prod_golden_milk", 2],
	]:
		var out_id: String = pair[0]
		var in_id: String = pair[1]
		var q: int = pair[2]
		var in_base: int = int(GameData.get_item(in_id).get("sell_price", 0))
		var in_val: int = int(floor(float(in_base) * (1.5 if q == 2 else 1.25)))
		var art_val: int = FARM_SCRIPT.compute_artisan_sell_value(out_id, q, in_id, q)
		assert_gte(art_val, int(floor(float(in_val) * 1.4)), "%s from %s q=%d must scale >= 1.4x input sell value" % [out_id, in_id, q])
		assert_gt(art_val, in_val, "Artisan processing must always be strictly profitable")

	# 4. MineController uses single TileMapLayer instead of 120 Sprite2Ds
	var mc := MINE_CTRL_SCRIPT.new()
	add_child_autofree(mc)
	await get_tree().process_frame
	mc.enter_mine(1)
	var tm_count: int = 0
	var floor_sprite_count: int = 0
	for ch in mc._floor_layer.get_children():
		if ch is TileMapLayer:
			tm_count += 1
		elif ch is Sprite2D:
			floor_sprite_count += 1
	assert_eq(tm_count, 1, "MineController must render 12x10 floor via 1 TileMapLayer")
	assert_eq(floor_sprite_count, 0, "MineController must have 0 individual floor Sprite2D nodes")
	assert_eq(_count_point_lights(mc), 0)

	# 5. All 17 sfx_*.wav.import files use IMA-ADPCM (compress/mode=1)
	var dir := DirAccess.open("res://assets/audio")
	assert_not_null(dir)
	var sfx_imports: int = 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if fname.begins_with("sfx_") and fname.ends_with(".wav.import"):
			sfx_imports += 1
			var txt: String = FileAccess.get_file_as_string("res://assets/audio/" + fname)
			assert_true(txt.contains("compress/mode=1"), "%s must use compress/mode=1 (IMA-ADPCM)" % fname)
		fname = dir.get_next()
	dir.list_dir_end()
	assert_eq(sfx_imports, 17, "All 17 sfx_*.wav.import files must be verified")

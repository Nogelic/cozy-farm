extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const FARM_TILE_SCRIPT := preload("res://scenes/farm/FarmTileManager.gd")

func before_each() -> void:
	SaveManager.reset_all_managers()
	AudioManager.set_muted(false)
	AudioManager.set_bgm_muted(false)
	AudioManager.set_sfx_muted(false)

func after_each() -> void:
	AudioManager.set_muted(false)
	AudioManager.set_bgm_muted(false)
	AudioManager.set_sfx_muted(false)
	AudioManager.save_audio_settings()
	SaveManager.reset_all_managers()

func test_deco_dirty_preserves_nodes_on_unrelated_tile_edits() -> void:
	var ft: Node2D = FARM_TILE_SCRIPT.new()
	add_child_autofree(ft)
	ft.reset_state(false)
	await get_tree().process_frame

	assert_true(ft.place_decoration(Vector2i(8, 8), "deco_lantern", false), "Should place lantern at (8,8)")
	assert_true(ft._deco_sprites.has("8,8"), "Lantern visual holder must exist")
	assert_false(ft._deco_dirty, "_deco_dirty must reset to false after syncing")

	var lantern_node: Node = ft._deco_sprites["8,8"] as Node
	assert_not_null(lantern_node)
	var lantern_id: int = lantern_node.get_instance_id()

	# Prepare inventory seed & water charge for unrelated farm tile edits
	InventoryManager.refill_watering_can()
	InventoryManager.stamina = 270
	InventoryManager.max_stamina = 270
	InventoryManager.slots[0] = { "item_id": "seed_parsnip", "qty": 3, "quality": 0 }
	InventoryManager.set_active_slot(0)

	# Hoe, water, and plant on unrelated tile (2,2)
	ft._on_tile_interacted(Vector2i(2, 2), "tool_hoe")
	assert_true(ft.tiles.get("2,2", {}).get("tilled", false), "Tile (2,2) must be tilled")
	assert_true(is_instance_valid(lantern_node), "Lantern node must not be freed on hoe")
	assert_eq((ft._deco_sprites["8,8"] as Node).get_instance_id(), lantern_id, "Lantern instance ID must be unchanged after hoe")

	ft._on_tile_interacted(Vector2i(2, 2), "tool_watering_can")
	assert_true(ft.tiles.get("2,2", {}).get("watered", false), "Tile (2,2) must be watered")
	assert_eq((ft._deco_sprites["8,8"] as Node).get_instance_id(), lantern_id, "Lantern instance ID must be unchanged after watering")

	ft._on_tile_interacted(Vector2i(2, 2), "seed_parsnip")
	assert_eq(str(ft.tiles.get("2,2", {}).get("crop_id", "")), "crop_parsnip", "Tile (2,2) must be planted")
	assert_eq((ft._deco_sprites["8,8"] as Node).get_instance_id(), lantern_id, "Lantern instance ID must be unchanged after planting")

	# Harvest tile (2,2) and confirm decoration node still preserved
	ft.tiles["2,2"]["days_grown"] = 4
	ft.tiles["2,2"]["ready"] = true
	ft._on_tile_interacted(Vector2i(2, 2), "tool_scythe")
	assert_eq(str(ft.tiles.get("2,2", {}).get("crop_id", "")), "", "Tile (2,2) must be harvested")
	assert_eq((ft._deco_sprites["8,8"] as Node).get_instance_id(), lantern_id, "Lantern instance ID must be unchanged after harvest")

	# Place second decoration and reclaim first decoration -> visuals update cleanly
	assert_true(ft.place_decoration(Vector2i(9, 8), "deco_stone_path", false), "Should place stone path at (9,8)")
	assert_true(ft._deco_sprites.has("9,8"), "Second decoration visual must be created")
	assert_true(ft.reclaim_decoration(Vector2i(8, 8)), "Should reclaim lantern at (8,8)")
	assert_false(ft.decorations.has("8,8"), "Reclaimed decoration must be removed from data")
	assert_false(ft._deco_sprites.has("8,8"), "Reclaimed decoration visual must be removed")
	assert_true(ft._deco_sprites.has("9,8"), "Remaining decoration visual must stay present")
	await get_tree().process_frame

func test_magic_chants_bloom_song_mana_guard_and_dead_code_removed() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	TimeManager.is_paused = false
	InventoryManager.max_mana = 100
	InventoryManager.mana = 50
	main.farm_tiles.tiles.clear()
	main.farm_tiles.mark_dirty()

	var chants: Node = main.hud.call("_ensure_magic_chants")
	assert_not_null(chants)
	assert_false(chants.has_method("cast_harvest_song"), "Unused cast_harvest_song dead code must be removed")

	# Zero growing crops -> deduct 0 mana
	chants.call("cast_bloom_song")
	assert_eq(InventoryManager.mana, 50, "cast_bloom_song must deduct 0 mana when no growing crops exist")

	# Place a growing crop at player's target tile -> deduct 30 mana and advance growth
	var center: Vector2i = main.player.get_target_grid_pos()
	var k := "%d,%d" % [center.x, center.y]
	main.farm_tiles.tiles[k] = {
		"tilled": true,
		"watered": true,
		"crop_id": "crop_parsnip",
		"days_grown": 2,
		"withered": false,
		"ready": false
	}
	main.farm_tiles.mark_dirty()

	chants.call("cast_bloom_song")
	assert_eq(InventoryManager.mana, 20, "cast_bloom_song must deduct 30 mana when growing crops exist")
	assert_eq(int(main.farm_tiles.tiles[k].get("days_grown", 0)), 3, "Growing crop must advance by 1 day")

func test_time_manager_festivals_and_save_panel_mute_sync() -> void:
	for season in TimeManager.SEASONS:
		var fests: Array[String] = TimeManager.get_season_festivals(season)
		var expected_harvest := "Hari %d: Festival Panen %s" % [TimeManager.DAYS_PER_SEASON, TimeManager.season_label_id(season)]
		assert_has(fests, expected_harvest, "%s festival list must include Day 28 Festival Panen" % season)

	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	AudioManager.set_muted(false)
	AudioManager.save_audio_settings()
	assert_eq(main.hud._mute_btn.text, "Audio: ON")

	main.hud.call("_toggle_save")
	var save_panel: PanelContainer = main.hud._save_panel
	assert_true(save_panel.visible, "SavePanel must open")
	var sp_mute: Button = save_panel.get("_mute_btn") as Button
	assert_not_null(sp_mute, "SavePanel must expose _mute_btn")
	assert_eq(sp_mute.text, "Suara: On")

	# Toggle mute via SavePanel -> persists settings & syncs HUD._mute_btn
	sp_mute.pressed.emit()
	assert_true(AudioManager.muted, "SavePanel mute toggle must mute AudioManager")
	assert_eq(sp_mute.text, "Suara: Off")
	assert_eq(main.hud._mute_btn.text, "Audio: OFF", "HUD._mute_btn must stay synced with SavePanel mute toggle")
	assert_true(bool(SaveManager.load_settings().get("muted", false)), "Mute state must persist via AudioManager.save_audio_settings()")

	# Toggle back via SavePanel
	sp_mute.pressed.emit()
	assert_false(AudioManager.muted)
	assert_eq(sp_mute.text, "Suara: On")
	assert_eq(main.hud._mute_btn.text, "Audio: ON")
	assert_false(bool(SaveManager.load_settings().get("muted", true)))

	# Toggle via HUD._mute_btn -> syncs SavePanel button too
	main.hud._mute_btn.pressed.emit()
	assert_true(AudioManager.muted)
	assert_eq(main.hud._mute_btn.text, "Audio: OFF")
	assert_eq(sp_mute.text, "Suara: Off", "SavePanel mute button must sync when HUD._mute_btn toggles")

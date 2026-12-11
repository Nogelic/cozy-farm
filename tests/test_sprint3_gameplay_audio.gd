extends GutTest

const InteractionHandler = preload("res://scenes/main/InteractionHandler.gd")
const FarmTileManagerScript = preload("res://scenes/farm/FarmTileManager.gd")

func before_each() -> void:
	InventoryManager.stamina = 270
	InventoryManager.max_stamina = 270
	InventoryManager.remove_meta("watering_lv2")
	InventoryManager.remove_meta("watering_lv3")
	InventoryManager.refill_watering_can()
	InventoryManager.smart_auto_tool = true
	InventoryManager.set_active_slot(0)

func test_watering_can_consumption_empty_guard_and_pond_refill() -> void:
	var ft: Node2D = FarmTileManagerScript.new()
	add_child(ft)
	ft.tiles.clear()
	ft.tiles["3,3"] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }

	# Consume 1 water charge and 2 stamina on normal watering
	var start_water: int = InventoryManager.get_watering_can_charge()
	assert_eq(start_water, 20, "Base watering can capacity should be 20")
	ft._on_tile_interacted(Vector2i(3, 3), "tool_watering_can")
	assert_true(ft.tiles["3,3"]["watered"], "Tile should be watered when can has water")
	assert_eq(InventoryManager.get_watering_can_charge(), 19, "Watering should consume 1 charge")
	assert_eq(InventoryManager.stamina, 268, "Watering should consume 2 stamina")

	# Drain can completely and verify empty guard does NOT waste stamina
	InventoryManager.water_charge = 0
	ft.tiles["4,3"] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }
	var stam_before_empty: int = InventoryManager.stamina
	ft._on_tile_interacted(Vector2i(4, 3), "tool_watering_can")
	assert_false(ft.tiles["4,3"]["watered"], "Tile must NOT be watered when can is empty")
	assert_eq(InventoryManager.stamina, stam_before_empty, "Empty watering can must NOT waste stamina")

	# Refill via PondSpot interaction
	var main_scene := load("res://scenes/main/Main.tscn") as PackedScene
	var main := main_scene.instantiate() as Node2D
	add_child(main)
	await get_tree().process_frame
	InventoryManager.water_charge = 0
	var can_slot: int = InventoryManager.find_hotbar_slot("tool_watering_can")
	if can_slot < 0:
		InventoryManager.slots[1] = { "item_id": "tool_watering_can", "qty": 1, "quality": 0 }
		can_slot = 1
	assert_true(can_slot >= 0, "Watering can must be in hotbar")
	InventoryManager.set_active_slot(can_slot)
	InteractionHandler._handle_pond(main)
	assert_eq(InventoryManager.get_watering_can_charge(), 20, "PondSpot interaction should refill watering can to max")
	main.queue_free()
	ft.queue_free()

func test_watering_can_save_load_and_legacy_fallback() -> void:
	InventoryManager.water_charge = 7
	assert_true(SaveManager.save_game({}, [], {}, 3), "Save slot 3 should succeed")
	InventoryManager.water_charge = 20
	var loaded: Dictionary = SaveManager.load_game(3)
	assert_false(loaded.is_empty(), "Loaded save should not be empty")
	assert_eq(InventoryManager.get_watering_can_charge(), 7, "Water charge must persist across save/load")

	# Legacy save without water_charge field -> defaults to max capacity
	var save_path: String = SaveManager.get_save_path(3)
	var f_read := FileAccess.open(save_path, FileAccess.READ)
	var parsed: Dictionary = JSON.parse_string(f_read.get_as_text())
	f_read.close()
	parsed["player"].erase("water_charge")
	var f_write := FileAccess.open(save_path, FileAccess.WRITE)
	f_write.store_string(JSON.stringify(parsed))
	f_write.close()
	InventoryManager.water_charge = 2
	SaveManager.load_game(3)
	assert_eq(InventoryManager.get_watering_can_charge(), 20, "Legacy save without water_charge must default to full")

func test_smart_auto_tool_resolution_and_manual_seed_planting() -> void:
	InventoryManager.smart_auto_tool = true
	var ready_tile := { "tilled": true, "watered": true, "crop_id": "crop_parsnip", "ready": true, "withered": false }
	assert_eq(InteractionHandler.resolve_smart_tool(ready_tile, "tool_axe"), "tool_scythe", "Mature crop should auto-resolve to scythe/harvest")

	var dry_planted := { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "ready": false, "withered": false }
	assert_eq(InteractionHandler.resolve_smart_tool(dry_planted, "tool_hoe"), "tool_watering_can", "Dry planted soil should auto-resolve to watering can")

	var dry_empty := { "tilled": true, "watered": false, "crop_id": "", "ready": false, "withered": false }
	assert_eq(InteractionHandler.resolve_smart_tool(dry_empty, "seed_parsnip"), "seed_parsnip", "Manual seed planting on empty tilled soil must not be overridden")

	var withered_tile := { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "ready": false, "withered": true }
	assert_eq(InteractionHandler.resolve_smart_tool(withered_tile, "tool_hoe"), "tool_scythe", "Withered crop should auto-resolve to scythe")

	var tree_tile := { "tilled": false, "tree": true }
	assert_eq(InteractionHandler.resolve_smart_tool(tree_tile, "tool_hoe"), "tool_axe", "Tree tile should auto-resolve to axe")

	InventoryManager.smart_auto_tool = false
	assert_eq(InteractionHandler.resolve_smart_tool(dry_planted, "tool_hoe"), "tool_hoe", "When smart_auto_tool is OFF, active tool must be preserved")

func test_audio_manager_persistence_and_lifecycle_safety() -> void:
	AudioManager.set_bgm_volume(0.45)
	AudioManager.set_sfx_volume(0.65)
	AudioManager.set_bgm_muted(true)
	AudioManager.set_sfx_muted(false)
	InventoryManager.smart_auto_tool = false
	AudioManager.save_audio_settings()

	# Reset in-memory values and reload
	AudioManager.set_bgm_volume(0.95)
	AudioManager.set_sfx_volume(0.10)
	AudioManager.set_bgm_muted(false)
	InventoryManager.smart_auto_tool = true
	AudioManager.load_audio_settings()

	assert_almost_eq(AudioManager.bgm_volume, 0.45, 0.01, "BGM volume must persist")
	assert_almost_eq(AudioManager.sfx_volume, 0.65, 0.01, "SFX volume must persist")
	assert_true(AudioManager.bgm_muted, "BGM mute must persist")
	assert_false(InventoryManager.smart_auto_tool, "smart_auto_tool must persist")

	# Lifecycle pause/resume safety
	AudioManager.set_muted(false)
	AudioManager.on_app_paused()
	var master_idx: int = AudioServer.get_bus_index("Master")
	assert_true(AudioServer.is_bus_mute(master_idx), "Master bus must mute on app pause")
	AudioManager.on_app_resumed()
	assert_false(AudioServer.is_bus_mute(master_idx), "Master bus must unmute on app resume")

	# Restore clean defaults
	AudioManager.set_bgm_muted(false)
	AudioManager.set_bgm_volume(0.70)
	AudioManager.set_sfx_volume(0.85)
	InventoryManager.smart_auto_tool = true
	AudioManager.save_audio_settings()

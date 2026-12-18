extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const FarmPathfinderScript := preload("res://scenes/farm/FarmPathfinder.gd")

func test_ysort_root_hosts_actors_and_props_above_soil() -> void:
	SaveManager.reset_all_managers()
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	var ysort := main.get_node_or_null("YSortRoot") as Node2D
	assert_not_null(ysort, "Main.tscn must have YSortRoot")
	assert_true(ysort.y_sort_enabled, "YSortRoot must have y_sort_enabled = true")
	assert_eq(main.player.get_parent(), ysort, "Player must be hosted under YSortRoot")
	assert_eq(main.npc_aria.get_parent(), ysort, "NPCAria must be hosted under YSortRoot")

	var soil := main.farm_tiles.get_node_or_null("SoilLayer") as TileMapLayer
	assert_not_null(soil, "SoilLayer must exist under FarmTileManager")
	assert_lt(soil.z_index, 0, "SoilLayer must stay below YSortRoot (z_index < 0)")

	main.farm_tiles.tiles["2,2"] = {
		"tilled": true,
		"watered": false,
		"crop_id": "crop_parsnip",
		"days_grown": 1,
		"withered": false,
		"ready": false
	}
	main.farm_tiles.mark_dirty()
	var prop_sp: Sprite2D = main.farm_tiles._prop_sprites.get(Vector2i(2, 2), null) as Sprite2D
	assert_not_null(prop_sp, "Crop prop sprite must be spawned")
	assert_eq(prop_sp.get_parent(), ysort, "FarmTileManager vertical prop visuals must live in YSortRoot")

func test_fluid_acceleration_and_astar_pond_steering() -> void:
	SaveManager.reset_all_managers()
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	TimeManager.is_paused = false
	main.player.velocity = Vector2.ZERO
	main.player.set_joystick_input(Vector2.RIGHT)
	main.player._physics_process(0.016)
	var speed_tick1: float = main.player.velocity.length()
	assert_gt(speed_tick1, 0.0, "Player must accelerate on first physics tick")
	assert_lt(speed_tick1, main.player.move_speed, "Player velocity must ramp smoothly (intermediate < max_speed)")
	main.player.set_joystick_input(Vector2.ZERO)

	var pf := FarmPathfinderScript.new()
	pf.rebuild(main.farm_tiles)
	# From left of pond (-12, 3) to right of pond (-4, 3): must route around pond basin (-10..-6, 2..5)
	var start_w: Vector2 = pf.cell_to_world_center(Vector2i(-12, 3))
	var goal_w: Vector2 = pf.cell_to_world_center(Vector2i(-4, 3))
	var path: PackedVector2Array = pf.get_world_path(start_w, goal_w)
	assert_gt(path.size(), 2, "AStarGrid2D must generate multi-waypoint path around Pond basin")
	for wp in path:
		var cell: Vector2i = pf.world_to_cell(wp)
		var in_pond: bool = cell.x >= -10 and cell.x <= -6 and cell.y >= 2 and cell.y <= 5
		assert_false(in_pond, "AStarGrid2D path must never cross blocked Pond basin cell %s" % str(cell))

	main.player.global_position = start_w
	main.player.move_to_world(goal_w)
	assert_true(main.player.is_tap_moving(), "Player must enter tap-move state with AStarGrid2D waypoints")
	assert_gt(main.player._tap_waypoints.size(), 2, "Player tap waypoints must use multi-step AStarGrid2D route")
	main.player.cancel_tap_move()

func test_3frame_tool_swing_and_directional_lv2_sweep() -> void:
	SaveManager.reset_all_managers()
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	var p_anim := main.player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	assert_not_null(p_anim, "Player must have AnimatedSprite2D")
	assert_gte(p_anim.sprite_frames.get_frame_count("tool_down"), 3, "tool_down must have >= 3 swing frames")

	InventoryManager.set_meta("hoe_lv2", true)
	InventoryManager.set_meta("watering_lv2", true)
	InventoryManager.stamina = 100
	main.farm_tiles.reset_state(false)

	# Facing DOWN -> perpendicular horizontal 1x3 (-1,0), (0,0), (1,0)
	main.player.facing_dir = Vector2.DOWN
	main.farm_tiles._on_tile_interacted(Vector2i(2, 2), "tool_hoe")
	assert_true(main.farm_tiles.tiles.get("1,2", {}).get("tilled", false), "Facing DOWN hoe_lv2 must till (1,2)")
	assert_true(main.farm_tiles.tiles.get("2,2", {}).get("tilled", false), "Facing DOWN hoe_lv2 must till (2,2)")
	assert_true(main.farm_tiles.tiles.get("3,2", {}).get("tilled", false), "Facing DOWN hoe_lv2 must till (3,2)")

	# Facing RIGHT -> perpendicular vertical 1x3 (0,-1), (0,0), (0,1)
	main.player.facing_dir = Vector2.RIGHT
	main.farm_tiles._on_tile_interacted(Vector2i(1, 1), "tool_hoe")
	assert_true(main.farm_tiles.tiles.get("1,0", {}).get("tilled", false), "Facing RIGHT hoe_lv2 must till (1,0)")
	assert_true(main.farm_tiles.tiles.get("1,1", {}).get("tilled", false), "Facing RIGHT hoe_lv2 must till (1,1)")
	assert_true(main.farm_tiles.tiles.get("1,2", {}).get("tilled", false), "Facing RIGHT hoe_lv2 must till (1,2)")

	main.farm_tiles._on_tile_interacted(Vector2i(1, 1), "tool_watering_can")
	assert_true(main.farm_tiles.tiles.get("1,0", {}).get("watered", false), "Facing RIGHT watering_lv2 must water (1,0)")
	assert_true(main.farm_tiles.tiles.get("1,2", {}).get("watered", false), "Facing RIGHT watering_lv2 must water (1,2)")

func test_npc_mid_interval_schedule_rain_and_distinct_dialogue() -> void:
	SaveManager.reset_all_managers()
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	TimeManager.weather_today = "sunny"
	main.npc_aria.global_position = Vector2(0, 0)
	main.npc_aria.apply_schedule_for_minute(700)
	# Aria default schedule: 660 -> (2, 2) => (32, 32)
	assert_eq(main.npc_aria.target_pos, Vector2(2 * 16.0, 2 * 16.0), "Aria mid-interval 700 must resolve 660 waypoint (2,2)")

	TimeManager.weather_today = "rain"
	main.npc_aria._last_sched_dest = Vector2.INF
	main.npc_aria.apply_schedule_for_minute(700)
	# Aria rain schedule: 660 -> (4, -2) => (64, -32)
	assert_eq(main.npc_aria.target_pos, Vector2(4 * 16.0, -2 * 16.0), "Aria rain schedule at 700 must resolve rain waypoint (4,-2)")

	main.npc_bima._last_sched_dest = Vector2.INF
	main.npc_bima.apply_schedule_for_minute(700)
	# Bima rain schedule: 660 -> (7, -2) => (112, -32)
	assert_eq(main.npc_bima.target_pos, Vector2(7 * 16.0, -2 * 16.0), "Bima rain schedule at 700 must resolve rain waypoint (7,-2)")

	var aria_line: String = main.npc_aria._pick_character_dialogue(0, "")
	var bima_line: String = main.npc_bima._pick_character_dialogue(0, "")
	assert_ne(aria_line, bima_line, "Aria and Bima must have distinct character dialogue")

func test_haptics_toggle_persists_safely_in_headless() -> void:
	var orig_haptics: bool = AudioManager.haptics_enabled
	AudioManager.set_haptics_enabled(false)
	AudioManager.save_audio_settings()
	AudioManager.haptics_enabled = true
	AudioManager.load_audio_settings()
	assert_false(AudioManager.haptics_enabled, "haptics_enabled=false must persist across save/load_audio_settings")
	AudioManager.play_haptic(20)
	AudioManager.set_haptics_enabled(true)
	AudioManager.save_audio_settings()
	AudioManager.play_haptic(20)
	AudioManager.set_haptics_enabled(orig_haptics)
	AudioManager.save_audio_settings()

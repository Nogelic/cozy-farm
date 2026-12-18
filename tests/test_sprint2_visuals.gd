extends GutTest

func _collect_color_rects(node: Node, out: Array[Node]) -> void:
	if node is ColorRect:
		out.append(node)
	for c in node.get_children():
		_collect_color_rects(c, out)

func test_zero_world_placeholder_color_rects() -> void:
	var main_scene := load("res://scenes/main/Main.tscn") as PackedScene
	assert_not_null(main_scene, "Main.tscn must load")
	var main := main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame

	var world_rects: Array[Node] = []
	for child in main.get_children():
		if child is CanvasLayer:
			continue
		_collect_color_rects(child, world_rects)
	assert_eq(world_rects.size(), 0, "Zero ColorRect placeholders allowed in world/characters/landmarks: %s" % str(world_rects))

	var touch := main.get_node_or_null("TouchControls")
	assert_not_null(touch, "TouchControls must exist")
	assert_false(touch.get_node("SafeArea/JoystickBase") is ColorRect, "JoystickBase must not be ColorRect")
	assert_false(touch.get_node("SafeArea/JoystickBase/Knob") is ColorRect, "Joystick Knob must not be ColorRect")
	main.queue_free()

func test_ysort_tilemaps_and_animated_sprites() -> void:
	var main_scene := load("res://scenes/main/Main.tscn") as PackedScene
	var main := main_scene.instantiate() as Node2D
	add_child(main)
	await get_tree().process_frame

	var ysort := main.get_node_or_null("YSortRoot") as Node2D
	assert_not_null(ysort, "YSortRoot must exist")
	assert_true(ysort.y_sort_enabled, "YSortRoot must have y_sort_enabled = true")
	var ft := main.get_node_or_null("FarmTileManager") as Node2D
	assert_not_null(ft, "FarmTileManager must exist")

	var ground := main.get_node_or_null("GroundLayer") as TileMapLayer
	var path := main.get_node_or_null("PathLayer") as TileMapLayer
	var soil := ft.get_node_or_null("SoilLayer") as TileMapLayer
	assert_not_null(ground, "GroundLayer TileMapLayer must exist")
	assert_not_null(path, "PathLayer TileMapLayer must exist")
	assert_not_null(soil, "SoilLayer TileMapLayer must exist")
	assert_not_null(ground.tile_set, "GroundLayer must have valid TileSet")
	assert_not_null(path.tile_set, "PathLayer must have valid TileSet")
	assert_not_null(soil.tile_set, "SoilLayer must have valid TileSet")

	var player := main.find_child("Player", true, false)
	var p_anim := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	assert_not_null(p_anim, "Player must use AnimatedSprite2D")
	assert_not_null(p_anim.sprite_frames, "Player AnimatedSprite2D must have SpriteFrames")
	assert_true(p_anim.sprite_frames.has_animation("walk_down"), "Player must have walk_down animation")
	assert_true(p_anim.sprite_frames.has_animation("tool_down"), "Player must have tool_down animation")

	var aria := main.find_child("NPCAria", true, false)
	var a_anim := aria.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	assert_not_null(a_anim, "NPCAria must use AnimatedSprite2D")
	assert_not_null(a_anim.sprite_frames, "NPCAria must have SpriteFrames")
	main.queue_free()

func test_day_night_weather_and_cozy_theme() -> void:
	var main_scene := load("res://scenes/main/Main.tscn") as PackedScene
	var main := main_scene.instantiate() as Node2D
	add_child(main)
	await get_tree().process_frame

	assert_not_null(main.get_node_or_null("DayNightModulate") as CanvasModulate, "DayNightModulate CanvasModulate must exist")
	var wp := main.player.get_node_or_null("WeatherParticles") as CPUParticles2D
	assert_not_null(wp, "WeatherParticles must exist on Player")
	wp.apply_weather("rain")
	assert_not_null(wp.texture, "Rain WeatherParticles must have non-null texture")
	wp.apply_weather("snow")
	assert_not_null(wp.texture, "Snow WeatherParticles must have non-null texture")

	var hud := main.get_node_or_null("HUD")
	var top_bar := hud.get_node_or_null("TopBar") as Control
	assert_not_null(top_bar.theme, "HUD TopBar must have CozyTheme applied")
	var panel_sb := top_bar.theme.get_stylebox("panel", "PanelContainer")
	assert_true(panel_sb is StyleBoxTexture, "PanelContainer must use 9-slice StyleBoxTexture")
	main.queue_free()

extends GutTest

const TitleScreenScene = preload("res://scenes/ui/TitleScreen.tscn")
const TitleScreenScript = preload("res://scenes/ui/TitleScreen.gd")

func _count_point_lights(node: Node) -> int:
	var count: int = 1 if node is PointLight2D else 0
	for child in node.get_children():
		count += _count_point_lights(child)
	return count

func test_titlescreen_zero_point_lights_and_diorama_nodes() -> void:
	var ts := TitleScreenScene.instantiate()
	add_child_autofree(ts)
	assert_eq(_count_point_lights(ts), 0, "TitleScreen must contain 0 PointLight2D nodes")
	var vista := ts.get_node_or_null("VistaLayer")
	assert_not_null(vista, "VistaLayer exists")
	for n in ["Cloud1", "Cloud2", "Cloud3", "VistaTreeLeft", "VistaTreeRight", "ChimneySmokeParticles", "LeafParticles", "VistaChicken", "VistaCow", "FireflyParticles"]:
		assert_not_null(vista.find_child(n, true, false), "%s exists in VistaLayer subtree" % n)

func test_diorama_process_resume_spike_clamped_and_bounded() -> void:
	var ts := TitleScreenScene.instantiate()
	add_child_autofree(ts)
	for _i in range(20):
		ts._process(0.25)
	ts._process(5.0)
	var chicken := ts.get_node("VistaLayer/VistaChicken") as Sprite2D
	var cow := ts.get_node("VistaLayer/VistaCow") as TextureRect
	assert_false(is_nan(chicken.position.x), "Chicken x not NaN")
	assert_false(is_nan(cow.position.x), "Cow x not NaN")
	assert_gte(chicken.position.x, 80.0, "Chicken stays within left meadow bound")
	assert_gte(cow.position.x, 140.0, "Cow stays within left meadow bound")

func test_format_continue_summary_and_empty_handling() -> void:
	assert_eq(TitleScreenScript.format_continue_summary({}), "", "Empty dict returns empty string")
	assert_eq(TitleScreenScript.format_continue_summary({"slot": 0}), "", "Invalid slot returns empty string")
	var s: String = TitleScreenScript.format_continue_summary({
		"slot": 2,
		"farm_name": "Kebun Senja",
		"season": "fall",
		"day": 14,
		"gold": 2500
	})
	assert_eq(s, "Slot 2 • Kebun Senja • Gugur Hr 14 • 2500G", "Formats continue summary cleanly")

func test_about_modal_and_fps_button_accessible() -> void:
	var ts := TitleScreenScene.instantiate()
	add_child_autofree(ts)
	assert_not_null(ts.about_btn, "About button exists")
	assert_not_null(ts._fps_btn, "FpsCapButton exists in settings modal")
	assert_not_null(ts._about_modal, "About modal exists")

func test_bgm_fade_in_respects_mute_and_zero_volume() -> void:
	var prev_muted: bool = AudioManager.muted
	var prev_bgm_muted: bool = AudioManager.bgm_muted
	var prev_vol: float = AudioManager.bgm_volume
	AudioManager.muted = true
	assert_false(AudioManager.should_fade_in_bgm(), "Respects global mute")
	AudioManager.muted = false
	AudioManager.bgm_muted = true
	assert_false(AudioManager.should_fade_in_bgm(), "Respects BGM mute")
	AudioManager.bgm_muted = false
	AudioManager.bgm_volume = 0.0
	assert_false(AudioManager.should_fade_in_bgm(), "Respects 0 volume")
	AudioManager.bgm_volume = 0.7
	assert_true(AudioManager.should_fade_in_bgm(), "Allows fade-in when unmuted and volume > 0")
	AudioManager.muted = prev_muted
	AudioManager.bgm_muted = prev_bgm_muted
	AudioManager.bgm_volume = prev_vol

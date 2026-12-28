extends GutTest

const FarmTileRenderer = preload("res://scenes/farm/FarmTileRenderer.gd")
const FarmCardExporterScript = preload("res://scenes/ui/FarmCardExporter.gd")

var _orig_max_fps: int = 60
var _orig_audio_max_fps: int = 60
var _orig_settings: Dictionary = {}

func before_each() -> void:
	_orig_max_fps = Engine.max_fps
	_orig_audio_max_fps = AudioManager.max_fps
	_orig_settings = SaveManager.load_settings()

func after_each() -> void:
	AudioManager.max_fps = _orig_audio_max_fps
	Engine.max_fps = _orig_max_fps
	if _orig_settings.is_empty():
		var abs_path: String = ProjectSettings.globalize_path(SaveManager.SETTINGS_PATH)
		if FileAccess.file_exists(abs_path):
			DirAccess.remove_absolute(abs_path)
	else:
		SaveManager.save_settings(_orig_settings)

func test_pixel_snap_enabled_in_project_settings() -> void:
	assert_true(bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", false)), "snap_2d_transforms_to_pixel must be true")
	assert_true(bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel", false)), "snap_2d_vertices_to_pixel must be true")

func test_sprinkler_preview_offsets_3x3_and_5x5() -> void:
	var lv1: Array[Vector2i] = FarmTileRenderer.get_sprinkler_preview_offsets("craft_sprinkler")
	assert_eq(lv1.size(), 8, "craft_sprinkler should have 8 surrounding tiles")
	assert_false(Vector2i.ZERO in lv1, "3x3 preview must exclude center tile")

	var lv2: Array[Vector2i] = FarmTileRenderer.get_sprinkler_preview_offsets("sprinkler_lv2")
	assert_eq(lv2.size(), 24, "sprinkler_lv2 should have 24 surrounding tiles")
	assert_false(Vector2i.ZERO in lv2, "5x5 preview must exclude center tile")

	var other: Array[Vector2i] = FarmTileRenderer.get_sprinkler_preview_offsets("tool_hoe")
	assert_eq(other.size(), 0, "non-sprinkler item must return empty offsets")

func test_battery_saver_max_fps_allowlist_and_roundtrip() -> void:
	assert_eq(AudioManager.sanitize_max_fps(30), 30)
	assert_eq(AudioManager.sanitize_max_fps(60), 60)
	assert_eq(AudioManager.sanitize_max_fps(0), 0)
	assert_eq(AudioManager.sanitize_max_fps(120), 60, "invalid 120 must sanitize to 60")
	assert_eq(AudioManager.sanitize_max_fps(-5), 60, "negative fps must sanitize to 60")

	AudioManager.set_max_fps(30, true)
	assert_eq(Engine.max_fps, 30, "Engine.max_fps must update to 30")
	var saved: Dictionary = SaveManager.load_settings()
	assert_eq(int(saved.get("max_fps", -1)), 30, "settings.json must persist max_fps=30")

	AudioManager.set_max_fps(0, true)
	AudioManager.load_audio_settings()
	assert_eq(AudioManager.max_fps, 0, "load_audio_settings must restore max_fps=0")
	assert_eq(Engine.max_fps, 0, "Engine.max_fps must restore to 0")

func test_sfx_pitch_jitter_bounds() -> void:
	var events := ["harvest", "till", "mine_hit", "coin", "ui_click", "footstep", "water"]
	for ev in events:
		var j: float = AudioManager.get_pitch_jitter_for_event(ev)
		assert_gt(j, 0.0, "jitter for %s must be > 0" % ev)
		assert_lte(j, 0.08, "jitter for %s must stay within 0.08" % ev)
		for _i in range(10):
			var p: float = AudioManager.compute_pitched_scale(j)
			assert_gte(p, 0.85, "pitch scale must be >= 0.85")
			assert_lte(p, 1.15, "pitch scale must be <= 1.15")
			assert_gt(p, 0.0, "pitch scale must be > 0")

func test_farm_card_exporter_control_and_headless_png() -> void:
	var expected_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.6.0"))
	var data := {
		"version": expected_ver,
		"farm_name": "Kebun Uji",
		"year": 2,
		"season": "Summer",
		"day": 14,
		"gold": 4321,
		"house_level": 2,
		"mine_floor": 9,
		"almanac_discovered": 12,
		"almanac_total": 24,
		"almanac_pct": 50,
		"ancient_tree_restored": true,
		"crops_count": 10,
		"machines_count": 3,
		"animals_count": 4,
	}
	for _c in range(3):
		var ctrl: Control = FarmCardExporterScript.build_card_control(data)
		assert_not_null(ctrl)
		var hdr: Label = ctrl.find_child("HeaderTitleLabel", true, false) as Label
		var meta: Label = ctrl.find_child("FarmMetaLabel", true, false) as Label
		var gold_lbl: Label = ctrl.find_child("GoldLabel", true, false) as Label
		var alm_lbl: Label = ctrl.find_child("AlmanacLabel", true, false) as Label
		assert_true(hdr.text.contains(expected_ver), "header must contain app version")
		assert_true(meta.text.contains("Kebun Uji"), "meta must contain farm name")
		assert_true(gold_lbl.text.contains("4321G"), "gold label must contain gold")
		assert_true(alm_lbl.text.contains("50%"), "almanac label must contain %")
		ctrl.free()

	for _e in range(3):
		var res: Dictionary = FarmCardExporterScript.export_card(1)
		assert_true(bool(res.get("ok", false)), "headless export_card must succeed")
		var abs_png: String = ProjectSettings.globalize_path(str(res.get("path", "")))
		var img := Image.load_from_file(abs_png)
		assert_not_null(img, "exported PNG must load cleanly")
		assert_eq(img.get_width(), 640)
		assert_eq(img.get_height(), 360)

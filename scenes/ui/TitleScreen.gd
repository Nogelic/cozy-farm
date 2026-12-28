extends Control

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const MAIN_SCENE_PATH: String = "res://scenes/main/Main.tscn"

@onready var safe_area_ctrl: Control = $SafeArea
@onready var contrast_scrim: Panel = get_node_or_null("SafeArea/ContrastScrim") as Panel
@onready var title_banner: PanelContainer = get_node_or_null("SafeArea/CenterBox/TitleBanner") as PanelContainer
@onready var continue_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/ContinueButton
@onready var continue_hint_lbl: Label = $SafeArea/CenterBox/MenuPanel/MenuVBox/ContinueHintLabel
@onready var select_farm_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/SelectFarmButton
@onready var settings_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/SettingsButton
@onready var about_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/AboutButton
@onready var quit_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/QuitButton
@onready var title_label: Label = $SafeArea/CenterBox/TitleBanner/BannerVBox/TitleLabel
@onready var subtitle_label: Label = $SafeArea/CenterBox/TitleBanner/BannerVBox/SubtitleLabel
@onready var backdrop_vista: TextureRect = get_node_or_null("VistaLayer/BackdropVista") as TextureRect
@onready var leaf_particles: CPUParticles2D = get_node_or_null("VistaLayer/LeafParticles") as CPUParticles2D
@onready var backdrop_particles: CPUParticles2D = $VistaLayer/FireflyParticles
@onready var vista_house: Control = get_node_or_null("VistaLayer/VistaHouse") as Control
@onready var vista_tree_left: Control = $VistaLayer/VistaTreeLeft
@onready var vista_tree_right: Control = $VistaLayer/VistaTreeRight
@onready var vista_chicken: Sprite2D = $VistaLayer/VistaChicken
@onready var vista_cow: TextureRect = $VistaLayer/VistaCow
@onready var cloud1: Control = $VistaLayer/Cloud1
@onready var cloud2: Control = $VistaLayer/Cloud2
@onready var cloud3: Control = $VistaLayer/Cloud3

var _diorama_time: float = 0.0
var _banner_sb: StyleBoxTexture = null
var _chicken_x: float = 138.0
var _chicken_dir: float = 1.0
var _chicken_pause: float = 0.0
var _chicken_base_y: float = 286.0
var _chicken_min_x: float = 80.0
var _chicken_max_x: float = 560.0
var _cow_x: float = 496.0
var _cow_dir: float = -1.0
var _cow_pause: float = 0.0
var _cow_base_y: float = 268.0
var _cow_min_x: float = 288.0
var _cow_max_x: float = 580.0
var _cow_init: bool = false
var _new_farm_from_slots: bool = true
var active_diorama_season: String = "spring"
var active_ancient_tree_bloom: bool = false
var _ancient_tree_bloom_glow: Sprite2D = null
var _ancient_tree_bloom_particles: CPUParticles2D = null
var _leaf_tex: Texture2D = null
var _snow_tex: Texture2D = null

var _slots_modal: PanelContainer
var _slots_list: VBoxContainer
var _new_farm_modal: PanelContainer
var _farm_name_input: LineEdit
var _pending_new_slot: int = 1
var _confirm_delete_modal: PanelContainer
var _confirm_delete_lbl: Label
var _pending_delete_slot: int = -1
var _settings_modal: PanelContainer
var _bgm_mute_btn: Button
var _bgm_slider: HSlider
var _sfx_mute_btn: Button
var _sfx_slider: HSlider
var _auto_tool_btn: Button
var _fps_btn: Button
var _about_modal: PanelContainer
var _exit_modal: PanelContainer
var _import_modal: PanelContainer
var _import_code_input: LineEdit
var _import_preview_lbl: Label
var _import_warning_lbl: Label
var _import_confirm_btn: Button
var _pending_import_slot: int = 1
var _parchment_sb: StyleBoxTexture

func _ready() -> void:
	if is_inside_tree() and get_tree():
		get_tree().set_quit_on_go_back(false)
		get_tree().set_auto_accept_quit(false)

	TimeManager.is_paused = true
	TimeManager.weather_today = "sunny"
	TimeManager.minute_of_day = TimeManager.START_MINUTE
	AudioManager.set_mine_context(false)
	AudioManager.update_bgm_for_context()
	AudioManager.fade_in_bgm(0.8)
	if vista_tree_left:
		vista_tree_left.pivot_offset = Vector2(vista_tree_left.size.x * 0.5, vista_tree_left.size.y)
	if vista_tree_right:
		vista_tree_right.pivot_offset = Vector2(vista_tree_right.size.x * 0.5, vista_tree_right.size.y)

	CozyTheme.apply_to_control(self)
	_parchment_sb = CozyTheme._make_9slice("res://assets/ui/panel_parchment_9slice.png", 5.0, 8.0)

	if contrast_scrim != null:
		var scrim_sb := StyleBoxFlat.new()
		scrim_sb.bg_color = Color(0.08, 0.05, 0.03, 0.36)
		scrim_sb.set_corner_radius_all(12)
		contrast_scrim.add_theme_stylebox_override("panel", scrim_sb)

	if title_label:
		title_label.add_theme_font_size_override("font_size", 22)
		title_label.add_theme_color_override("font_color", Color(0.99, 0.96, 0.86))
		title_label.add_theme_color_override("font_outline_color", Color(0.20, 0.11, 0.05, 0.95))
		title_label.add_theme_constant_override("outline_size", 3)
	if subtitle_label:
		var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.6.1"))
		subtitle_label.text = "v%s — Kehidupan Kebun Tenang" % app_ver
		subtitle_label.add_theme_font_size_override("font_size", 10)
		subtitle_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
	if continue_hint_lbl:
		continue_hint_lbl.add_theme_font_size_override("font_size", 9)
		continue_hint_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.76))

	if title_banner != null:
		_banner_sb = CozyTheme._make_9slice("res://assets/ui/panel_wood_9slice.png", 6.0, 8.0)
		title_banner.add_theme_stylebox_override("panel", _banner_sb)

	if ResourceLoader.exists("res://assets/sprites/particle_leaf.png"):
		_leaf_tex = load("res://assets/sprites/particle_leaf.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/particle_snow.png"):
		_snow_tex = load("res://assets/sprites/particle_snow.png") as Texture2D
	if backdrop_particles and ResourceLoader.exists("res://assets/sprites/particle_firefly.png"):
		backdrop_particles.texture = load("res://assets/sprites/particle_firefly.png") as Texture2D

	_setup_ancient_tree_bloom()

	continue_btn.pressed.connect(_on_continue_pressed)
	select_farm_btn.pressed.connect(_open_slots_modal)
	settings_btn.pressed.connect(_open_settings_modal)
	about_btn.pressed.connect(_open_about_modal)
	quit_btn.pressed.connect(_open_exit_modal)

	_build_slots_modal()
	_build_new_farm_modal()
	_build_confirm_delete_modal()
	_build_settings_modal()
	_build_about_modal()
	_build_exit_modal()
	_build_import_modal()

	refresh_continue_state()
	_apply_safe_area()
	if get_viewport() and not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)

func _exit_tree() -> void:
	if Engine.has_singleton("AudioManager") or get_node_or_null("/root/AudioManager") != null:
		AudioManager.cancel_bgm_fade()

func _setup_ancient_tree_bloom() -> void:
	if vista_tree_right == null:
		return
	if ResourceLoader.exists("res://assets/sprites/light_glow.png"):
		_ancient_tree_bloom_glow = Sprite2D.new()
		_ancient_tree_bloom_glow.name = "AncientTreeBloomGlow"
		_ancient_tree_bloom_glow.texture = load("res://assets/sprites/light_glow.png") as Texture2D
		_ancient_tree_bloom_glow.position = Vector2(36.0, 26.0)
		_ancient_tree_bloom_glow.scale = Vector2(1.4, 1.4)
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_ancient_tree_bloom_glow.material = add_mat
		_ancient_tree_bloom_glow.modulate = Color(1.0, 0.90, 0.50, 0.48)
		_ancient_tree_bloom_glow.visible = false
		vista_tree_right.add_child(_ancient_tree_bloom_glow)
	_ancient_tree_bloom_particles = CPUParticles2D.new()
	_ancient_tree_bloom_particles.name = "AncientTreeBloomParticles"
	_ancient_tree_bloom_particles.position = Vector2(36.0, 28.0)
	_ancient_tree_bloom_particles.amount = 10
	_ancient_tree_bloom_particles.lifetime = 3.0
	_ancient_tree_bloom_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_ancient_tree_bloom_particles.emission_sphere_radius = 22.0
	_ancient_tree_bloom_particles.direction = Vector2(0.0, -1.0)
	_ancient_tree_bloom_particles.spread = 80.0
	_ancient_tree_bloom_particles.gravity = Vector2(0.0, -6.0)
	_ancient_tree_bloom_particles.initial_velocity_min = 4.0
	_ancient_tree_bloom_particles.initial_velocity_max = 11.0
	_ancient_tree_bloom_particles.scale_amount_min = 0.7
	_ancient_tree_bloom_particles.scale_amount_max = 1.3
	if ResourceLoader.exists("res://assets/sprites/particle_firefly.png"):
		_ancient_tree_bloom_particles.texture = load("res://assets/sprites/particle_firefly.png") as Texture2D
	_ancient_tree_bloom_particles.color = Color(1.0, 0.88, 0.48, 0.85)
	_ancient_tree_bloom_particles.emitting = false
	_ancient_tree_bloom_particles.visible = false
	vista_tree_right.add_child(_ancient_tree_bloom_particles)

func apply_save_reactive_diorama(summary: Dictionary) -> void:
	var season_raw: String = str(summary.get("season", "spring")).to_lower()
	if season_raw == "autumn":
		season_raw = "fall"
	if not (season_raw in ["spring", "summer", "fall", "winter"]):
		season_raw = "spring"
	active_diorama_season = season_raw
	active_ancient_tree_bloom = bool(summary.get("ancient_tree_restored", false))

	var sky_tint := Color(1.0, 1.0, 1.0, 1.0)
	var leaf_col := Color(0.88, 0.96, 0.72, 0.72)
	var firefly_col := Color(1.0, 0.92, 0.55, 0.72)
	var cloud_tint := Color(1.0, 0.99, 0.94, 0.86)
	var tree_tint := Color(1.0, 1.0, 1.0, 1.0)
	var use_snow_tex: bool = false
	match season_raw:
		"summer":
			sky_tint = Color(1.04, 1.00, 0.90, 1.0)
			leaf_col = Color(0.68, 0.95, 0.54, 0.76)
			firefly_col = Color(1.0, 0.94, 0.45, 0.80)
			cloud_tint = Color(1.0, 0.98, 0.90, 0.86)
			tree_tint = Color(1.02, 1.04, 0.92, 1.0)
		"fall":
			sky_tint = Color(1.08, 0.84, 0.64, 1.0)
			leaf_col = Color(0.98, 0.56, 0.24, 0.84)
			firefly_col = Color(1.0, 0.76, 0.36, 0.78)
			cloud_tint = Color(1.0, 0.88, 0.76, 0.84)
			tree_tint = Color(1.12, 0.82, 0.54, 1.0)
		"winter":
			sky_tint = Color(0.86, 0.94, 1.06, 1.0)
			leaf_col = Color(0.94, 0.98, 1.0, 0.86)
			firefly_col = Color(0.82, 0.94, 1.0, 0.72)
			cloud_tint = Color(0.94, 0.97, 1.0, 0.88)
			tree_tint = Color(0.86, 0.94, 1.06, 1.0)
			use_snow_tex = true

	if backdrop_vista != null:
		backdrop_vista.modulate = sky_tint
	if leaf_particles != null:
		leaf_particles.color = leaf_col
		if use_snow_tex and _snow_tex != null:
			leaf_particles.texture = _snow_tex
		elif _leaf_tex != null:
			leaf_particles.texture = _leaf_tex
	if backdrop_particles != null:
		backdrop_particles.color = firefly_col
	for cl in [cloud1, cloud2, cloud3]:
		if cl != null:
			cl.modulate = cloud_tint
	if vista_tree_left != null:
		vista_tree_left.modulate = tree_tint
	if vista_tree_right != null:
		vista_tree_right.modulate = Color(1.08, 1.06, 0.82, 1.0) if active_ancient_tree_bloom else tree_tint
	if _ancient_tree_bloom_glow != null:
		_ancient_tree_bloom_glow.visible = active_ancient_tree_bloom
	if _ancient_tree_bloom_particles != null:
		_ancient_tree_bloom_particles.visible = active_ancient_tree_bloom
		_ancient_tree_bloom_particles.emitting = active_ancient_tree_bloom

func _process(delta: float) -> void:
	var dt: float = minf(maxf(delta, 0.0), 0.1)
	_diorama_time += dt
	var vp_w: float = get_viewport_rect().size.x
	if vp_w <= 0.0:
		vp_w = 640.0

	if _banner_sb != null:
		var dy: float = sin(_diorama_time * 1.8) * 2.2
		_banner_sb.content_margin_top = 8.0 + dy
		_banner_sb.content_margin_bottom = 8.0 - dy

	_step_cloud(cloud1, 8.5, dt, vp_w)
	_step_cloud(cloud2, 5.2, dt, vp_w)
	_step_cloud(cloud3, 11.0, dt, vp_w)

	if vista_tree_left:
		vista_tree_left.rotation = sin(_diorama_time * 1.1) * 0.025
	if vista_tree_right:
		vista_tree_right.rotation = sin(_diorama_time * 0.95 + 1.4) * 0.022
	if _ancient_tree_bloom_glow != null and _ancient_tree_bloom_glow.visible:
		_ancient_tree_bloom_glow.modulate.a = 0.36 + 0.16 * sin(_diorama_time * 2.4)

	if vista_chicken:
		var min_cx: float = _chicken_min_x
		var max_cx: float = maxf(min_cx + 120.0, _chicken_max_x)
		if _chicken_pause > 0.0:
			_chicken_pause -= dt
		else:
			_chicken_x += _chicken_dir * 16.0 * dt
			if _chicken_x >= max_cx:
				_chicken_x = max_cx
				_chicken_dir = -1.0
				_chicken_pause = 1.2
			elif _chicken_x <= min_cx:
				_chicken_x = min_cx
				_chicken_dir = 1.0
				_chicken_pause = 1.2
		vista_chicken.position.x = _chicken_x
		vista_chicken.position.y = _chicken_base_y + absf(sin(_diorama_time * 4.2)) * -2.0
		vista_chicken.flip_h = _chicken_dir < 0.0

	if vista_cow:
		if not _cow_init:
			_cow_init = true
			_cow_x = clampf(vista_cow.position.x, _cow_min_x, _cow_max_x)
		var min_wx: float = _cow_min_x
		var max_wx: float = maxf(min_wx + 120.0, _cow_max_x)
		if _cow_pause > 0.0:
			_cow_pause -= dt
		else:
			_cow_x += _cow_dir * 10.0 * dt
			if _cow_x >= max_wx:
				_cow_x = max_wx
				_cow_dir = -1.0
				_cow_pause = 2.0
			elif _cow_x <= min_wx:
				_cow_x = min_wx
				_cow_dir = 1.0
				_cow_pause = 2.0
		vista_cow.position.x = _cow_x
		vista_cow.position.y = _cow_base_y + sin(_diorama_time * 2.1) * 1.2
		vista_cow.flip_h = _cow_dir < 0.0

func _step_cloud(cloud: Control, speed: float, dt: float, vp_w: float) -> void:
	if cloud == null:
		return
	cloud.position.x += speed * dt
	var w: float = maxf(40.0, cloud.size.x)
	if cloud.position.x > vp_w + 40.0:
		cloud.position.x = -w - 40.0

func _apply_safe_area() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	apply_safe_area_margins(m, get_viewport().get_visible_rect().size)

func apply_safe_area_margins(m: Dictionary, vp_size: Vector2 = Vector2.ZERO) -> void:
	if safe_area_ctrl != null:
		safe_area_ctrl.offset_left = float(m.get("left", 0.0))
		safe_area_ctrl.offset_top = float(m.get("top", 0.0))
		safe_area_ctrl.offset_right = -float(m.get("right", 0.0))
		safe_area_ctrl.offset_bottom = -float(m.get("bottom", 0.0))
	var eff_vp: Vector2 = vp_size
	if eff_vp.x <= 0.0 or eff_vp.y <= 0.0:
		if is_inside_tree() and get_viewport() != null:
			eff_vp = get_viewport().get_visible_rect().size
	if eff_vp.x <= 0.0 or eff_vp.y <= 0.0:
		eff_vp = Vector2(640.0, 360.0)
	if leaf_particles != null:
		leaf_particles.position = Vector2(eff_vp.x * 0.5, 40.0)
		leaf_particles.emission_rect_extents = Vector2(eff_vp.x * 0.5, 20.0)
	if backdrop_particles != null:
		backdrop_particles.position = Vector2(eff_vp.x * 0.5, eff_vp.y * 0.5)
		backdrop_particles.emission_rect_extents = Vector2(eff_vp.x * 0.5, eff_vp.y * 0.42)
	_chicken_min_x = 80.0
	_chicken_max_x = maxf(220.0, eff_vp.x - 80.0)
	_chicken_base_y = eff_vp.y - 74.0
	_chicken_x = clampf(_chicken_x, _chicken_min_x, _chicken_max_x)
	if vista_chicken != null:
		vista_chicken.position = Vector2(_chicken_x, _chicken_base_y)
	_cow_min_x = maxf(140.0, eff_vp.x * 0.45)
	_cow_max_x = maxf(280.0, eff_vp.x - 60.0)
	_cow_base_y = eff_vp.y - 92.0
	_cow_x = clampf(_cow_x if _cow_init else (eff_vp.x - 144.0), _cow_min_x, _cow_max_x)
	_cow_init = true
	if vista_cow != null:
		vista_cow.position = Vector2(_cow_x, _cow_base_y)

static func format_continue_summary(meta: Dictionary) -> String:
	if meta.is_empty():
		return ""
	var slot_num: int = int(meta.get("slot", 0))
	if slot_num <= 0:
		return ""
	var raw_name: String = str(meta.get("farm_name", SaveManager.DEFAULT_FARM_NAME))
	var fname: String = SaveManager.sanitize_farm_name(raw_name)
	var season_raw: String = str(meta.get("season", "spring")).to_lower()
	var season_lbl: String = "Semi"
	match season_raw:
		"spring": season_lbl = "Semi"
		"summer": season_lbl = "Panas"
		"fall": season_lbl = "Gugur"
		"winter": season_lbl = "Salju"
		_: season_lbl = season_raw.capitalize()
	var day_num: int = maxi(1, int(meta.get("day", 1)))
	var gold_num: int = maxi(0, int(meta.get("gold", 0)))
	return "Slot %d • %s • %s Hr %d • %dG" % [slot_num, fname, season_lbl, day_num, gold_num]

func refresh_continue_state() -> void:
	var has_save: bool = SaveManager.has_any_save()
	continue_btn.disabled = false
	var hero_sb := StyleBoxFlat.new()
	hero_sb.bg_color = Color(0.24, 0.50, 0.22, 0.96)
	hero_sb.border_color = Color(0.88, 0.78, 0.42, 0.95)
	hero_sb.set_border_width_all(2)
	hero_sb.set_corner_radius_all(6)
	continue_btn.add_theme_stylebox_override("normal", hero_sb)
	if has_save:
		var last_slot: int = SaveManager.get_last_slot()
		var info: Dictionary = SaveManager.get_slot_summary(last_slot)
		info["slot"] = last_slot
		continue_btn.text = "Lanjutkan"
		select_farm_btn.text = "Kebun Baru / Pilih Slot"
		var summary: String = format_continue_summary(info)
		continue_hint_lbl.text = summary if summary != "" else "Slot %d" % last_slot
		apply_save_reactive_diorama(info)
	else:
		continue_btn.text = "Mulai Kebun Baru"
		select_farm_btn.text = "Pilih Slot"
		continue_hint_lbl.text = "Belum ada kebun tersimpan — mulai petualangan baru!"
		apply_save_reactive_diorama({})

func _season_label(season: String) -> String:
	return TimeManager.season_label_id(season)

func _format_unix_timestamp(unix_ts: int) -> String:
	if unix_ts <= 0:
		return "Baru"
	var tz: Dictionary = Time.get_time_zone_from_system()
	var bias_sec: int = int(tz.get("bias", 0)) * 60
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(unix_ts + bias_sec)
	return "%02d/%02d %02d:%02d" % [
		int(dt.get("day", 1)),
		int(dt.get("month", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0))
	]

func _on_continue_pressed() -> void:
	AudioManager.play_sfx_named("ui_click")
	if not SaveManager.has_any_save():
		_close_all_modals()
		_open_new_farm_modal(1, false)
		return
	var last_slot: int = SaveManager.get_last_slot()
	if last_slot <= 0:
		_open_slots_modal()
		return
	_start_loaded_slot(last_slot)

func _start_loaded_slot(slot: int) -> void:
	SaveManager.prepare_load_slot(slot)
	TimeManager.is_paused = false
	_transition_to_main()

func _start_new_farm(slot: int, farm_name: String) -> void:
	SaveManager.prepare_new_farm(slot, farm_name)
	TimeManager.is_paused = false
	_transition_to_main()

func _transition_to_main() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	SaveManager.set_meta("_pending_scene_fade_in", true)
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)
		return
	var fade := ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.05, 0.04, 0.07, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)
	var tw: Tween = create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.18)
	tw.tween_callback(func():
		if is_inside_tree() and get_tree() != null:
			get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	)

func _close_all_modals() -> void:
	for modal in [_slots_modal, _new_farm_modal, _confirm_delete_modal, _settings_modal, _about_modal, _exit_modal, _import_modal]:
		if modal != null:
			modal.visible = false

func _make_modal_panel(node_name: String, width: float, height: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(width, height)
	panel.offset_left = -width * 0.5
	panel.offset_top = -height * 0.5
	panel.offset_right = width * 0.5
	panel.offset_bottom = height * 0.5
	var sb := CozyTheme._make_9slice("res://assets/ui/panel_wood_9slice.png", 6.0, 10.0)
	panel.add_theme_stylebox_override("panel", sb)
	safe_area_ctrl.add_child(panel)
	return panel

func _build_slots_modal() -> void:
	_slots_modal = _make_modal_panel("SlotsModal", 460.0, 260.0)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)

	var hdr := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = "Pilih Kebun (Slot 1–3)"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	hdr.add_child(lbl)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(68, 40)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_slots_modal.visible = false
	)
	hdr.add_child(close_btn)
	vbox.add_child(hdr)

	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(436, 200)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_list = VBoxContainer.new()
	_slots_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_slots_list)
	vbox.add_child(scroll)

	_slots_modal.add_child(vbox)

func _open_slots_modal() -> void:
	AudioManager.play_sfx_named("ui_click")
	_close_all_modals()
	rebuild_slot_cards()
	CozyTheme.animate_panel_open(_slots_modal)

func rebuild_slot_cards() -> void:
	for c in _slots_list.get_children():
		c.queue_free()
	for slot in [1, 2, 3]:
		var info: Dictionary = SaveManager.get_slot_summary(slot)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _parchment_sb)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.add_theme_constant_override("separation", 2)

		var title_lbl := Label.new()
		title_lbl.add_theme_font_size_override("font_size", 11)
		title_lbl.add_theme_color_override("font_color", Color(0.36, 0.19, 0.06))
		var detail_lbl := Label.new()
		detail_lbl.add_theme_font_size_override("font_size", 9)
		detail_lbl.add_theme_color_override("font_color", Color(0.18, 0.10, 0.05))

		if bool(info.get("exists", false)):
			var fname: String = str(info.get("farm_name", SaveManager.DEFAULT_FARM_NAME))
			title_lbl.text = "Slot %d — %s" % [slot, fname]
			detail_lbl.text = "%s Hr %d, Th %d  •  %dG  •  %d Ternak  •  %s" % [
				_season_label(str(info.get("season", "spring"))),
				int(info.get("day", 1)),
				int(info.get("year", 1)),
				int(info.get("gold", 0)),
				int(info.get("livestock_count", 0)),
				_format_unix_timestamp(int(info.get("last_saved_unix", 0)))
			]
			text_col.add_child(title_lbl)
			text_col.add_child(detail_lbl)
			row.add_child(text_col)

			var play_btn := Button.new()
			play_btn.name = "LoadSlot%dButton" % slot
			play_btn.text = "Main"
			play_btn.focus_mode = Control.FOCUS_NONE
			play_btn.custom_minimum_size = Vector2(58, 40)
			play_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				_start_loaded_slot(slot)
			)
			row.add_child(play_btn)

			var copy_btn := Button.new()
			copy_btn.name = "CopyBackupSlot%dButton" % slot
			copy_btn.text = "Salin Backup"
			copy_btn.focus_mode = Control.FOCUS_NONE
			copy_btn.custom_minimum_size = Vector2(78, 40)
			copy_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				var code: String = SaveManager.export_slot_code(slot)
				if code != "":
					DisplayServer.clipboard_set(code)
					detail_lbl.text = "✓ Kode backup COZYFARM1 disalin ke clipboard!"
			)
			row.add_child(copy_btn)

			var imp_btn := Button.new()
			imp_btn.name = "ImportSlot%dButton" % slot
			imp_btn.text = "Impor Kode"
			imp_btn.focus_mode = Control.FOCUS_NONE
			imp_btn.custom_minimum_size = Vector2(74, 40)
			imp_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				_open_import_modal(slot)
			)
			row.add_child(imp_btn)

			var del_btn := Button.new()
			del_btn.name = "DeleteSlot%dButton" % slot
			del_btn.text = "Hapus"
			del_btn.focus_mode = Control.FOCUS_NONE
			del_btn.custom_minimum_size = Vector2(54, 40)
			del_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				_open_confirm_delete(slot, fname)
			)
			row.add_child(del_btn)
		else:
			title_lbl.text = "Slot %d — %s" % [slot, "Data Rusak" if bool(info.get("corrupted", false)) else "Kosong"]
			detail_lbl.text = "Mulai petualangan kebun baru di slot ini."
			text_col.add_child(title_lbl)
			text_col.add_child(detail_lbl)
			row.add_child(text_col)

			var new_btn := Button.new()
			new_btn.name = "NewFarmSlot%dButton" % slot
			new_btn.text = "+ Kebun Baru"
			new_btn.focus_mode = Control.FOCUS_NONE
			new_btn.custom_minimum_size = Vector2(98, 40)
			new_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				_open_new_farm_modal(slot, true)
			)
			row.add_child(new_btn)

			var imp_empty_btn := Button.new()
			imp_empty_btn.name = "ImportSlot%dButton" % slot
			imp_empty_btn.text = "Impor Kode"
			imp_empty_btn.focus_mode = Control.FOCUS_NONE
			imp_empty_btn.custom_minimum_size = Vector2(74, 40)
			imp_empty_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				_open_import_modal(slot)
			)
			row.add_child(imp_empty_btn)

			if bool(info.get("corrupted", false)):
				var del_corrupt := Button.new()
				del_corrupt.text = "Hapus"
				del_corrupt.custom_minimum_size = Vector2(54, 40)
				del_corrupt.focus_mode = Control.FOCUS_NONE
				del_corrupt.pressed.connect(func():
					AudioManager.play_sfx_named("ui_click")
					_open_confirm_delete(slot, "Slot %d (Rusak)" % slot)
				)
				row.add_child(del_corrupt)

		card.add_child(row)
		_slots_list.add_child(card)

func _build_new_farm_modal() -> void:
	_new_farm_modal = _make_modal_panel("NewFarmModal", 300.0, 152.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var hdr := Label.new()
	hdr.text = "Buat Kebun Baru"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	vb.add_child(hdr)

	_farm_name_input = LineEdit.new()
	_farm_name_input.name = "FarmNameInput"
	_farm_name_input.placeholder_text = SaveManager.DEFAULT_FARM_NAME
	_farm_name_input.text = SaveManager.DEFAULT_FARM_NAME
	_farm_name_input.max_length = 24
	vb.add_child(_farm_name_input)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var cancel_btn := Button.new()
	cancel_btn.text = "Batal"
	cancel_btn.custom_minimum_size = Vector2(88, 40)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_new_farm_modal.visible = false
	)
	var start_btn := Button.new()
	start_btn.name = "StartNewFarmButton"
	start_btn.text = "Mulai"
	start_btn.custom_minimum_size = Vector2(108, 40)
	start_btn.focus_mode = Control.FOCUS_NONE
	start_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		var chosen_name: String = _farm_name_input.text.strip_edges()
		if chosen_name == "":
			chosen_name = SaveManager.DEFAULT_FARM_NAME
		_start_new_farm(_pending_new_slot, chosen_name)
	)
	btn_row.add_child(cancel_btn)
	btn_row.add_child(start_btn)
	vb.add_child(btn_row)
	_new_farm_modal.add_child(vb)

func _open_new_farm_modal(slot: int, from_slots: bool = true) -> void:
	_pending_new_slot = slot
	_new_farm_from_slots = from_slots
	_farm_name_input.text = SaveManager.DEFAULT_FARM_NAME
	CozyTheme.animate_panel_open(_new_farm_modal)

func _build_confirm_delete_modal() -> void:
	_confirm_delete_modal = _make_modal_panel("ConfirmDeleteModal", 310.0, 140.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_confirm_delete_lbl = Label.new()
	_confirm_delete_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_delete_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_delete_lbl.add_theme_font_size_override("font_size", 11)
	_confirm_delete_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	vb.add_child(_confirm_delete_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 8)
	var cancel_btn := Button.new()
	cancel_btn.text = "Batal"
	cancel_btn.custom_minimum_size = Vector2(88, 40)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_confirm_delete_modal.visible = false
	)
	var yes_btn := Button.new()
	yes_btn.name = "ConfirmDeleteButton"
	yes_btn.text = "Ya, Hapus"
	yes_btn.custom_minimum_size = Vector2(104, 40)
	yes_btn.focus_mode = Control.FOCUS_NONE
	yes_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		if _pending_delete_slot >= 1:
			SaveManager.delete_slot(_pending_delete_slot)
		_confirm_delete_modal.visible = false
		rebuild_slot_cards()
		refresh_continue_state()
	)
	btn_row.add_child(cancel_btn)
	btn_row.add_child(yes_btn)
	vb.add_child(btn_row)
	_confirm_delete_modal.add_child(vb)

func _open_confirm_delete(slot: int, farm_name: String) -> void:
	_pending_delete_slot = slot
	_confirm_delete_lbl.text = "Hapus Slot %d (%s) secara permanen?" % [slot, farm_name]
	CozyTheme.animate_panel_open(_confirm_delete_modal)

func _build_settings_modal() -> void:
	_settings_modal = _make_modal_panel("SettingsModal", 310.0, 276.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)

	var hdr := Label.new()
	hdr.text = "Pengaturan"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	vb.add_child(hdr)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 8)
	_bgm_mute_btn = Button.new()
	_bgm_mute_btn.focus_mode = Control.FOCUS_NONE
	_bgm_mute_btn.custom_minimum_size = Vector2(82, 40)
	_bgm_slider = HSlider.new()
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 1.0
	_bgm_slider.step = 0.05
	_bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_mute_btn.pressed.connect(func():
		AudioManager.set_bgm_muted(not AudioManager.bgm_muted)
		AudioManager.save_audio_settings()
		_sync_settings_ui()
		AudioManager.play_sfx_named("ui_click")
	)
	_bgm_slider.value_changed.connect(func(v: float):
		AudioManager.set_bgm_volume(v)
	)
	_bgm_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.save_audio_settings()
	)
	bgm_row.add_child(_bgm_mute_btn)
	bgm_row.add_child(_bgm_slider)
	vb.add_child(bgm_row)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 8)
	_sfx_mute_btn = Button.new()
	_sfx_mute_btn.focus_mode = Control.FOCUS_NONE
	_sfx_mute_btn.custom_minimum_size = Vector2(82, 40)
	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_mute_btn.pressed.connect(func():
		AudioManager.set_sfx_muted(not AudioManager.sfx_muted)
		AudioManager.save_audio_settings()
		_sync_settings_ui()
		if not AudioManager.sfx_muted:
			AudioManager.play_sfx_named("ui_click")
	)
	_sfx_slider.value_changed.connect(func(v: float):
		AudioManager.set_sfx_volume(v)
	)
	_sfx_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.save_audio_settings()
	)
	sfx_row.add_child(_sfx_mute_btn)
	sfx_row.add_child(_sfx_slider)
	vb.add_child(sfx_row)

	_auto_tool_btn = Button.new()
	_auto_tool_btn.custom_minimum_size = Vector2(0, 40)
	_auto_tool_btn.focus_mode = Control.FOCUS_NONE
	_auto_tool_btn.pressed.connect(func():
		InventoryManager.smart_auto_tool = not InventoryManager.smart_auto_tool
		AudioManager.save_audio_settings()
		_sync_settings_ui()
		AudioManager.play_sfx_named("ui_click")
	)
	vb.add_child(_auto_tool_btn)

	_fps_btn = Button.new()
	_fps_btn.name = "FpsCapButton"
	_fps_btn.custom_minimum_size = Vector2(0, 44)
	_fps_btn.focus_mode = Control.FOCUS_NONE
	_fps_btn.pressed.connect(func():
		AudioManager.cycle_max_fps()
		_sync_settings_ui()
		AudioManager.play_sfx_named("ui_click")
	)
	vb.add_child(_fps_btn)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_settings_modal.visible = false
	)
	vb.add_child(close_btn)
	_settings_modal.add_child(vb)

func _sync_settings_ui() -> void:
	_bgm_mute_btn.text = "BGM: OFF" if AudioManager.bgm_muted else "BGM: ON"
	_bgm_slider.set_value_no_signal(AudioManager.bgm_volume)
	_sfx_mute_btn.text = "SFX: OFF" if AudioManager.sfx_muted else "SFX: ON"
	_sfx_slider.set_value_no_signal(AudioManager.sfx_volume)
	_auto_tool_btn.text = "Auto-Alat: ON" if InventoryManager.smart_auto_tool else "Auto-Alat: OFF"
	if _fps_btn != null:
		_fps_btn.text = AudioManager.get_max_fps_label(AudioManager.max_fps)

func _open_settings_modal() -> void:
	AudioManager.play_sfx_named("ui_click")
	_close_all_modals()
	_sync_settings_ui()
	if is_inside_tree() and get_viewport() != null:
		SafeAreaHelper.center_panel_in_viewport(_settings_modal, Vector2(310.0, 276.0), SafeAreaHelper.get_viewport_safe_margins(get_viewport()), get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(_settings_modal)

func _build_about_modal() -> void:
	_about_modal = _make_modal_panel("AboutModal", 380.0, 245.0)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)

	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.6.1"))
	var hdr := Label.new()
	hdr.name = "AboutTitleLabel"
	hdr.text = "Tentang & Lisensi — Cozy Farm v%s" % app_ver
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.theme_type_variation = &"WoodLabel"
	hdr.add_theme_font_size_override("font_size", 12)
	vb.add_child(hdr)

	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(352, 146)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var body := Label.new()
	body.name = "AboutLicenseText"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.theme_type_variation = &"WoodLabel"
	body.add_theme_font_size_override("font_size", 8)
	body.text = (
		"Cozy Farm Android v%s\n"
		+ "Game simulasi kebun 2D 100%% offline — tanpa iklan, tanpa pelacak, tanpa izin jaringan.\n\n"
		+ "Aset Visual & Audio: 100%% karya orisinal dalam repositori (assets/CREDITS.md) di bawah lisensi CC0 1.0 Universal.\n"
		+ "Kode Game: Lisensi MIT (lihat LICENSE di repositori).\n\n"
		+ "--- Pemberitahuan Lisensi Pihak Ketiga ---\n"
		+ "Godot Engine (MIT License):\n"
		+ "Copyright (c) 2014-present Godot Engine contributors.\n"
		+ "Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.\n"
		+ "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED.\n\n"
		+ "GUT (Godot Unit Test) — MIT License (hanya dipakai saat pengembangan/pengujian)."
	) % app_ver
	scroll.add_child(body)
	vb.add_child(scroll)

	var close_btn := Button.new()
	close_btn.name = "CloseAboutButton"
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_about_modal.visible = false
	)
	vb.add_child(close_btn)
	_about_modal.add_child(vb)

func _open_about_modal() -> void:
	AudioManager.play_sfx_named("ui_click")
	_close_all_modals()
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(_about_modal, Vector2(380.0, 245.0), m, get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(_about_modal)

func _build_exit_modal() -> void:
	_exit_modal = _make_modal_panel("ExitConfirmModal", 270.0, 128.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = "Keluar dari Cozy Farm?"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	vb.add_child(lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	var no_btn := Button.new()
	no_btn.text = "Batal"
	no_btn.custom_minimum_size = Vector2(88, 40)
	no_btn.focus_mode = Control.FOCUS_NONE
	no_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_exit_modal.visible = false
	)
	var yes_btn := Button.new()
	yes_btn.name = "ConfirmQuitButton"
	yes_btn.text = "Ya, Keluar"
	yes_btn.custom_minimum_size = Vector2(104, 40)
	yes_btn.focus_mode = Control.FOCUS_NONE
	yes_btn.pressed.connect(func():
		if is_inside_tree() and get_tree():
			get_tree().quit()
	)
	btn_row.add_child(no_btn)
	btn_row.add_child(yes_btn)
	vb.add_child(btn_row)
	_exit_modal.add_child(vb)

func _open_exit_modal() -> void:
	AudioManager.play_sfx_named("ui_click")
	_close_all_modals()
	CozyTheme.animate_panel_open(_exit_modal)

func _build_import_modal() -> void:
	_import_modal = _make_modal_panel("ImportCodeModal", 360.0, 195.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var hdr := Label.new()
	hdr.text = "Impor Kode Backup (COZYFARM1)"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	vb.add_child(hdr)

	var in_row := HBoxContainer.new()
	in_row.add_theme_constant_override("separation", 6)
	_import_code_input = LineEdit.new()
	_import_code_input.name = "ImportCodeInput"
	_import_code_input.placeholder_text = "Tempel kode COZYFARM1:..."
	_import_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	in_row.add_child(_import_code_input)
	var paste_btn := Button.new()
	paste_btn.text = "Tempel"
	paste_btn.custom_minimum_size = Vector2(68, 40)
	paste_btn.focus_mode = Control.FOCUS_NONE
	paste_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_import_code_input.text = DisplayServer.clipboard_get()
		_preview_import_input()
	)
	in_row.add_child(paste_btn)
	vb.add_child(in_row)

	_import_preview_lbl = Label.new()
	_import_preview_lbl.text = "Tempel kode lalu tekan Periksa Kode."
	_import_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_import_preview_lbl.add_theme_font_size_override("font_size", 10)
	_import_preview_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
	vb.add_child(_import_preview_lbl)

	_import_warning_lbl = Label.new()
	_import_warning_lbl.name = "ImportOverwriteWarning"
	_import_warning_lbl.visible = false
	_import_warning_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_import_warning_lbl.add_theme_font_size_override("font_size", 10)
	_import_warning_lbl.add_theme_color_override("font_color", Color(1.0, 0.66, 0.61))
	vb.add_child(_import_warning_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var check_btn := Button.new()
	check_btn.text = "Periksa Kode"
	check_btn.custom_minimum_size = Vector2(96, 40)
	check_btn.focus_mode = Control.FOCUS_NONE
	check_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_preview_import_input()
	)
	_import_confirm_btn = Button.new()
	_import_confirm_btn.name = "ConfirmImportButton"
	_import_confirm_btn.text = "Konfirmasi Impor"
	_import_confirm_btn.custom_minimum_size = Vector2(114, 40)
	_import_confirm_btn.focus_mode = Control.FOCUS_NONE
	_import_confirm_btn.disabled = true
	_import_confirm_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		var res: Dictionary = SaveManager.import_slot_code(_pending_import_slot, _import_code_input.text)
		if bool(res.get("ok", false)):
			_import_modal.visible = false
			rebuild_slot_cards()
			refresh_continue_state()
			CozyTheme.animate_panel_open(_slots_modal)
		else:
			_import_preview_lbl.text = str(res.get("error", "Impor gagal."))
	)
	var cancel_btn := Button.new()
	cancel_btn.text = "Batal"
	cancel_btn.custom_minimum_size = Vector2(72, 40)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_import_modal.visible = false
		CozyTheme.animate_panel_open(_slots_modal)
	)
	btn_row.add_child(check_btn)
	btn_row.add_child(_import_confirm_btn)
	btn_row.add_child(cancel_btn)
	vb.add_child(btn_row)
	_import_modal.add_child(vb)

func _open_import_modal(slot: int) -> void:
	_pending_import_slot = slot
	_close_all_modals()
	_import_code_input.text = ""
	_import_preview_lbl.text = "Impor ke Slot %d: tempel kode COZYFARM1 lalu tekan Periksa." % slot
	_import_warning_lbl.visible = false
	_import_warning_lbl.text = ""
	_import_confirm_btn.text = "Konfirmasi Impor"
	_import_confirm_btn.disabled = true
	if is_inside_tree() and get_viewport() != null:
		SafeAreaHelper.center_panel_in_viewport(_import_modal, Vector2(360.0, 236.0), SafeAreaHelper.get_viewport_safe_margins(get_viewport()), get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(_import_modal)

func _preview_import_input() -> void:
	var res: Dictionary = SaveManager.preview_import_code(_import_code_input.text)
	if not bool(res.get("ok", false)):
		_import_confirm_btn.disabled = true
		_import_confirm_btn.text = "Konfirmasi Impor"
		_import_warning_lbl.visible = false
		_import_preview_lbl.text = str(res.get("error", "Kode tidak valid."))
		return
	var s: Dictionary = res["summary"]
	_import_confirm_btn.disabled = false
	var existing: Dictionary = SaveManager.get_slot_summary(_pending_import_slot)
	if bool(existing.get("exists", false)):
		_import_warning_lbl.text = "⚠️ Slot %d berisi kebun '%s' — save lama akan ditimpa!" % [
			_pending_import_slot,
			str(existing.get("farm_name", SaveManager.DEFAULT_FARM_NAME))
		]
		_import_warning_lbl.visible = true
		_import_confirm_btn.text = "Timpa & Impor"
	else:
		_import_warning_lbl.visible = false
		_import_warning_lbl.text = ""
		_import_confirm_btn.text = "Konfirmasi Impor"
	_import_preview_lbl.text = "Slot %d ← %s\n%s Hari %d (Th %d) • %dG • Rumah Lv.%d" % [
		_pending_import_slot,
		str(s.get("farm_name", SaveManager.DEFAULT_FARM_NAME)),
		_season_label(str(s.get("season", "spring"))),
		int(s.get("day", 1)),
		int(s.get("year", 1)),
		int(s.get("gold", 0)),
		int(s.get("house_level", 1))
	]

func handle_back_request() -> bool:
	if _import_modal != null and _import_modal.visible:
		_import_modal.visible = false
		if _slots_modal != null:
			_slots_modal.visible = true
		return true
	if _new_farm_modal != null and _new_farm_modal.visible:
		_new_farm_modal.visible = false
		if _new_farm_from_slots and _slots_modal != null:
			_slots_modal.visible = true
		return true
	if _confirm_delete_modal != null and _confirm_delete_modal.visible:
		_confirm_delete_modal.visible = false
		if _slots_modal != null:
			_slots_modal.visible = true
		return true
	if _slots_modal != null and _slots_modal.visible:
		_slots_modal.visible = false
		return true
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.visible = false
		return true
	if _about_modal != null and _about_modal.visible:
		_about_modal.visible = false
		return true
	if _exit_modal != null and _exit_modal.visible:
		_exit_modal.visible = false
		return true
	_open_exit_modal()
	return true

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel", false):
		if handle_back_request():
			var vp: Viewport = get_viewport()
			if vp:
				vp.set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back_request()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioManager.on_app_paused()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioManager.on_app_resumed()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_inside_tree() and get_tree():
			get_tree().quit()

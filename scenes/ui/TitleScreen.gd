extends Control

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const MAIN_SCENE_PATH: String = "res://scenes/main/Main.tscn"

@onready var safe_area_ctrl: Control = $SafeArea
@onready var continue_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/ContinueButton
@onready var continue_hint_lbl: Label = $SafeArea/CenterBox/MenuPanel/MenuVBox/ContinueHintLabel
@onready var select_farm_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/SelectFarmButton
@onready var settings_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/SettingsButton
@onready var quit_btn: Button = $SafeArea/CenterBox/MenuPanel/MenuVBox/QuitButton
@onready var title_label: Label = $SafeArea/CenterBox/TitleBanner/BannerVBox/TitleLabel
@onready var subtitle_label: Label = $SafeArea/CenterBox/TitleBanner/BannerVBox/SubtitleLabel
@onready var backdrop_particles: CPUParticles2D = $VistaLayer/FireflyParticles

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
var _exit_modal: PanelContainer
var _parchment_sb: StyleBoxTexture

func _ready() -> void:
	if is_inside_tree() and get_tree():
		get_tree().set_quit_on_go_back(false)
		get_tree().set_auto_accept_quit(false)

	TimeManager.is_paused = true
	TimeManager.weather_today = "sunny"
	TimeManager.minute_of_day = TimeManager.START_MINUTE
	AudioManager.update_bgm_for_context()

	CozyTheme.apply_to_control(self)
	_parchment_sb = CozyTheme._make_9slice("res://assets/ui/panel_parchment_9slice.png", 5.0, 8.0)

	if title_label:
		title_label.add_theme_font_size_override("font_size", 22)
		title_label.add_theme_color_override("font_color", Color(0.99, 0.96, 0.86))
		title_label.add_theme_color_override("font_outline_color", Color(0.20, 0.11, 0.05, 0.95))
		title_label.add_theme_constant_override("outline_size", 3)
	if subtitle_label:
		var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.1.1"))
		subtitle_label.text = "v%s — Kehidupan Kebun Tenang" % app_ver
		subtitle_label.add_theme_font_size_override("font_size", 10)
		subtitle_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
	if continue_hint_lbl:
		continue_hint_lbl.add_theme_font_size_override("font_size", 9)
		continue_hint_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.76))

	var title_banner := get_node_or_null("SafeArea/CenterBox/TitleBanner") as PanelContainer
	if title_banner:
		var banner_sb := CozyTheme._make_9slice("res://assets/ui/panel_wood_9slice.png", 6.0, 8.0)
		title_banner.add_theme_stylebox_override("panel", banner_sb)

	if backdrop_particles and ResourceLoader.exists("res://assets/sprites/particle_firefly.png"):
		backdrop_particles.texture = load("res://assets/sprites/particle_firefly.png") as Texture2D

	continue_btn.pressed.connect(_on_continue_pressed)
	select_farm_btn.pressed.connect(_open_slots_modal)
	settings_btn.pressed.connect(_open_settings_modal)
	quit_btn.pressed.connect(_open_exit_modal)

	_build_slots_modal()
	_build_new_farm_modal()
	_build_confirm_delete_modal()
	_build_settings_modal()
	_build_exit_modal()

	refresh_continue_state()
	_apply_safe_area()
	if get_viewport() and not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)

func _apply_safe_area() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	apply_safe_area_margins(m)

func apply_safe_area_margins(m: Dictionary) -> void:
	if safe_area_ctrl == null:
		return
	safe_area_ctrl.offset_left = float(m.get("left", 0.0))
	safe_area_ctrl.offset_top = float(m.get("top", 0.0))
	safe_area_ctrl.offset_right = -float(m.get("right", 0.0))
	safe_area_ctrl.offset_bottom = -float(m.get("bottom", 0.0))

func refresh_continue_state() -> void:
	var has_save: bool = SaveManager.has_any_save()
	continue_btn.disabled = not has_save
	if has_save:
		var last_slot: int = SaveManager.get_last_slot()
		var info: Dictionary = SaveManager.get_slot_summary(last_slot)
		var fname: String = str(info.get("farm_name", SaveManager.DEFAULT_FARM_NAME))
		continue_hint_lbl.text = "Slot %d • %s • %s Hr %d (%dg)" % [
			last_slot,
			fname,
			_season_label(str(info.get("season", "spring"))),
			int(info.get("day", 1)),
			int(info.get("gold", 0))
		]
	else:
		continue_hint_lbl.text = "Belum ada kebun tersimpan — pilih Pilih Kebun!"

func _season_label(season: String) -> String:
	match season.to_lower():
		"spring": return "Semi"
		"summer": return "Panas"
		"fall": return "Gugur"
		"winter": return "Salju"
		_: return season.capitalize()

func _format_unix_timestamp(unix_ts: int) -> String:
	if unix_ts <= 0:
		return "Baru"
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(unix_ts)
	return "%02d/%02d %02d:%02d" % [
		int(dt.get("day", 1)),
		int(dt.get("month", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0))
	]

func _on_continue_pressed() -> void:
	AudioManager.play_sfx_named("ui_click")
	var last_slot: int = SaveManager.get_last_slot()
	if last_slot <= 0:
		_open_slots_modal()
		return
	_start_loaded_slot(last_slot)

func _start_loaded_slot(slot: int) -> void:
	SaveManager.prepare_load_slot(slot)
	TimeManager.is_paused = false
	if is_inside_tree() and get_tree():
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _start_new_farm(slot: int, farm_name: String) -> void:
	SaveManager.prepare_new_farm(slot, farm_name)
	TimeManager.is_paused = false
	if is_inside_tree() and get_tree():
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _close_all_modals() -> void:
	for modal in [_slots_modal, _new_farm_modal, _confirm_delete_modal, _settings_modal, _exit_modal]:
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
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_slots_modal.visible = false
	)
	hdr.add_child(close_btn)
	vbox.add_child(hdr)

	var scroll := ScrollContainer.new()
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
	_slots_modal.visible = true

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
		var detail_lbl := Label.new()
		detail_lbl.add_theme_font_size_override("font_size", 9)

		if bool(info.get("exists", false)):
			var fname: String = str(info.get("farm_name", SaveManager.DEFAULT_FARM_NAME))
			title_lbl.text = "Slot %d — %s" % [slot, fname]
			detail_lbl.text = "%s Hr %d, Th %d  •  %dg  •  %d Ternak  •  %s" % [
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
			play_btn.custom_minimum_size = Vector2(58, 28)
			play_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				_start_loaded_slot(slot)
			)
			row.add_child(play_btn)

			var del_btn := Button.new()
			del_btn.name = "DeleteSlot%dButton" % slot
			del_btn.text = "Hapus"
			del_btn.focus_mode = Control.FOCUS_NONE
			del_btn.custom_minimum_size = Vector2(54, 28)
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
			new_btn.custom_minimum_size = Vector2(98, 28)
			new_btn.pressed.connect(func():
				AudioManager.play_sfx_named("ui_click")
				_open_new_farm_modal(slot)
			)
			row.add_child(new_btn)

			if bool(info.get("corrupted", false)):
				var del_corrupt := Button.new()
				del_corrupt.text = "Hapus"
				del_corrupt.focus_mode = Control.FOCUS_NONE
				del_corrupt.pressed.connect(func():
					AudioManager.play_sfx_named("ui_click")
					_open_confirm_delete(slot, "Slot %d (Rusak)" % slot)
				)
				row.add_child(del_corrupt)

		card.add_child(row)
		_slots_list.add_child(card)

func _build_new_farm_modal() -> void:
	_new_farm_modal = _make_modal_panel("NewFarmModal", 300.0, 140.0)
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
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_new_farm_modal.visible = false
	)
	var start_btn := Button.new()
	start_btn.name = "StartNewFarmButton"
	start_btn.text = "Mulai"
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

func _open_new_farm_modal(slot: int) -> void:
	_pending_new_slot = slot
	_farm_name_input.text = SaveManager.DEFAULT_FARM_NAME
	_new_farm_modal.visible = true

func _build_confirm_delete_modal() -> void:
	_confirm_delete_modal = _make_modal_panel("ConfirmDeleteModal", 310.0, 126.0)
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
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_confirm_delete_modal.visible = false
	)
	var yes_btn := Button.new()
	yes_btn.name = "ConfirmDeleteButton"
	yes_btn.text = "Ya, Hapus"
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
	_confirm_delete_modal.visible = true

func _build_settings_modal() -> void:
	_settings_modal = _make_modal_panel("SettingsModal", 300.0, 178.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)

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
	_bgm_mute_btn.custom_minimum_size = Vector2(76, 24)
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
		AudioManager.save_audio_settings()
	)
	bgm_row.add_child(_bgm_mute_btn)
	bgm_row.add_child(_bgm_slider)
	vb.add_child(bgm_row)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 8)
	_sfx_mute_btn = Button.new()
	_sfx_mute_btn.focus_mode = Control.FOCUS_NONE
	_sfx_mute_btn.custom_minimum_size = Vector2(76, 24)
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
		AudioManager.save_audio_settings()
	)
	sfx_row.add_child(_sfx_mute_btn)
	sfx_row.add_child(_sfx_slider)
	vb.add_child(sfx_row)

	_auto_tool_btn = Button.new()
	_auto_tool_btn.focus_mode = Control.FOCUS_NONE
	_auto_tool_btn.pressed.connect(func():
		InventoryManager.smart_auto_tool = not InventoryManager.smart_auto_tool
		AudioManager.save_audio_settings()
		_sync_settings_ui()
		AudioManager.play_sfx_named("ui_click")
	)
	vb.add_child(_auto_tool_btn)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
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

func _open_settings_modal() -> void:
	AudioManager.play_sfx_named("ui_click")
	_close_all_modals()
	_sync_settings_ui()
	_settings_modal.visible = true

func _build_exit_modal() -> void:
	_exit_modal = _make_modal_panel("ExitConfirmModal", 270.0, 114.0)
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
	no_btn.focus_mode = Control.FOCUS_NONE
	no_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_exit_modal.visible = false
	)
	var yes_btn := Button.new()
	yes_btn.name = "ConfirmQuitButton"
	yes_btn.text = "Ya, Keluar"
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
	_exit_modal.visible = true

func handle_back_request() -> bool:
	if _new_farm_modal != null and _new_farm_modal.visible:
		_new_farm_modal.visible = false
		return true
	if _confirm_delete_modal != null and _confirm_delete_modal.visible:
		_confirm_delete_modal.visible = false
		return true
	if _slots_modal != null and _slots_modal.visible:
		_slots_modal.visible = false
		return true
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.visible = false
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

extends Node

signal fish_caught(fish_id: String)
signal fish_caught_quality(fish_id: String, quality: int)
signal fish_escaped()

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

@export var bar_gravity: float = 180.0
@export var bar_lift: float = 260.0
@export var bar_height: float = 60.0
@export var track_height: float = 200.0

var is_active: bool = false
var target_fish_id: String = "fish_carp"
var last_catch_quality: int = 0
var bar_y: float = 100.0
var bar_vel: float = 0.0
var fish_y: float = 100.0
var fish_target_y: float = 100.0
var progress: float = 0.35
var _is_holding: bool = false
var _hold_touch_ids: Dictionary = {}
var _mouse_holding: bool = false
var _key_holding: bool = false
var _app_paused: bool = false
var _fish_timer: float = 0.0
var _base_bar_height: float = 60.0
var _elapsed_time: float = 0.0
var _overlap_time: float = 0.0
var _fish_speed: float = 75.0
var _fish_interval_min: float = 0.6
var _fish_interval_max: float = 1.4

var _ui_root: Control
var _panel: PanelContainer
var _title_lbl: Label
var _catch_bar: ColorRect
var _fish_icon: TextureRect
var _progress_fill: ColorRect

func _ready() -> void:
	_base_bar_height = bar_height
	_build_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_active:
		cancel_minigame()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_app_paused = true
		_reset_hold_state()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = false

func _reset_hold_state() -> void:
	_hold_touch_ids.clear()
	_mouse_holding = false
	_key_holding = false
	_is_holding = false

func _sync_hold_state() -> void:
	_is_holding = (not _hold_touch_ids.is_empty()) or _mouse_holding or _key_holding

func _build_ui() -> void:
	var host: Node = get_parent() if get_parent() else self
	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.visible = false
	CozyTheme.apply_to_control(_ui_root)
	if host == self:
		host.add_child(_ui_root)
	else:
		host.add_child.call_deferred(_ui_root)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", CozyTheme._make_9slice("res://assets/ui/panel_parchment_9slice.png", 5.0, 8.0))
	_ui_root.add_child(_panel)
	_recenter_panel()

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "Tahan layar!"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 11)
	vbox.add_child(_title_lbl)

	var meter_row := HBoxContainer.new()
	meter_row.alignment = BoxContainer.ALIGNMENT_CENTER
	meter_row.add_theme_constant_override("separation", 14)
	vbox.add_child(meter_row)

	var track_frame := PanelContainer.new()
	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = Color(0.22, 0.14, 0.08, 1.0)
	frame_sb.border_color = Color(0.45, 0.30, 0.18, 1.0)
	frame_sb.set_border_width_all(2)
	frame_sb.set_corner_radius_all(3)
	frame_sb.set_content_margin_all(2)
	track_frame.add_theme_stylebox_override("panel", frame_sb)
	meter_row.add_child(track_frame)

	var track := ColorRect.new()
	track.color = Color(0.08, 0.22, 0.38, 0.98)
	track.custom_minimum_size = Vector2(38, track_height)
	track.size = Vector2(38, track_height)
	track_frame.add_child(track)

	var water_shimmer := ColorRect.new()
	water_shimmer.color = Color(0.18, 0.44, 0.66, 0.38)
	water_shimmer.position = Vector2(4, 0)
	water_shimmer.size = Vector2(8, track_height)
	water_shimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(water_shimmer)

	_catch_bar = ColorRect.new()
	_catch_bar.color = Color(0.26, 0.84, 0.42, 0.86)
	_catch_bar.position = Vector2(2, bar_y)
	_catch_bar.size = Vector2(34, bar_height)
	_catch_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_catch_bar)

	var bar_inner := ColorRect.new()
	bar_inner.color = Color(0.72, 1.0, 0.78, 0.45)
	bar_inner.position = Vector2(3, 3)
	bar_inner.size = Vector2(6, maxf(8.0, bar_height - 6.0))
	bar_inner.anchor_bottom = 1.0
	bar_inner.offset_bottom = -3.0
	bar_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_catch_bar.add_child(bar_inner)

	_fish_icon = TextureRect.new()
	_fish_icon.name = "FishIcon"
	_fish_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fish_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fish_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fish_icon.custom_minimum_size = Vector2(22, 22)
	_fish_icon.size = Vector2(22, 22)
	_fish_icon.position = Vector2(8, fish_y - 11.0)
	_fish_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fish_icon.texture = ItemIconAtlas.get_icon(target_fish_id)
	track.add_child(_fish_icon)

	var prog_frame := PanelContainer.new()
	prog_frame.add_theme_stylebox_override("panel", frame_sb)
	meter_row.add_child(prog_frame)

	var prog_bg := ColorRect.new()
	prog_bg.color = Color(0.14, 0.14, 0.18, 0.96)
	prog_bg.custom_minimum_size = Vector2(14, track_height)
	prog_bg.size = Vector2(14, track_height)
	prog_frame.add_child(prog_bg)

	_progress_fill = ColorRect.new()
	_progress_fill.color = Color(0.32, 0.92, 0.56, 1.0)
	_progress_fill.position = Vector2(0, track_height * (1.0 - progress))
	_progress_fill.size = Vector2(14, track_height * progress)
	prog_bg.add_child(_progress_fill)

func _recenter_panel() -> void:
	if _panel == null:
		return
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(vp)
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(640.0, 360.0)
	SafeAreaHelper.center_panel_in_viewport(_panel, Vector2(170.0, 260.0), m, vp_size)

static func get_fish_profile(fish_id: String) -> Dictionary:
	match fish_id:
		"fish_carp":
			return { "speed": 62.0, "interval_min": 0.75, "interval_max": 1.45 }
		"fish_catfish":
			return { "speed": 78.0, "interval_min": 0.60, "interval_max": 1.25 }
		"fish_salmon", "fish_ice_perch":
			return { "speed": 94.0, "interval_min": 0.48, "interval_max": 1.05 }
		"fish_tuna":
			return { "speed": 110.0, "interval_min": 0.40, "interval_max": 0.92 }
		"fish_legend_spring", "fish_legend_summer", "fish_legend_fall", "fish_legend_winter":
			return { "speed": 134.0, "interval_min": 0.30, "interval_max": 0.72 }
		_:
			return { "speed": 75.0, "interval_min": 0.60, "interval_max": 1.40 }

static func compute_catch_quality(overlap_ratio: float, elapsed: float) -> int:
	if overlap_ratio >= 0.85 and elapsed <= 6.5:
		return 2
	if overlap_ratio >= 0.68:
		return 1
	return 0

func pick_fish_for_conditions(season: String, weather: String) -> String:
	var s: String = season.to_lower()
	var w: String = weather.to_lower()
	var pool: Array[String] = ["fish_carp"]
	if w == "rain" or w == "storm":
		pool.append("fish_catfish")
		pool.append("fish_catfish")
	match s:
		"spring", "fall":
			pool.append("fish_salmon")
		"summer":
			pool.append("fish_tuna")
		"winter":
			pool.append("fish_ice_perch")
	if (w == "rain" or w == "storm") and InventoryManager.get_meta("rod_lv2", false) and randf() < 0.06:
		match s:
			"spring": return "fish_legend_spring"
			"summer": return "fish_legend_summer"
			"fall": return "fish_legend_fall"
			"winter": return "fish_legend_winter"
	return pool[randi() % pool.size()]

func start_minigame(fish_id: String, extra_bar_height: float = 0.0) -> void:
	target_fish_id = fish_id
	last_catch_quality = 0
	var buff_bonus: float = 14.0 if InventoryManager.get_meta("active_buff", {}).get("type", "") == "fishing" else 0.0
	bar_height = _base_bar_height + extra_bar_height + buff_bonus
	var profile: Dictionary = get_fish_profile(fish_id)
	_fish_speed = float(profile.get("speed", 75.0))
	_fish_interval_min = float(profile.get("interval_min", 0.6))
	_fish_interval_max = float(profile.get("interval_max", 1.4))
	is_active = true
	_app_paused = false
	_reset_hold_state()
	_elapsed_time = 0.0
	_overlap_time = 0.0
	_fish_timer = 0.0
	bar_y = track_height * 0.5
	bar_vel = 0.0
	fish_y = track_height * 0.5
	fish_target_y = randf_range(16.0, track_height - 16.0)
	progress = 0.35
	TimeManager.is_paused = true
	_recenter_panel()
	if _catch_bar:
		_catch_bar.size.y = bar_height
	if _fish_icon:
		_fish_icon.texture = ItemIconAtlas.get_icon(fish_id)
		_fish_icon.position.y = clampf(fish_y - 11.0, 0.0, track_height - 22.0)
	if _ui_root:
		_ui_root.visible = true
		if _panel:
			CozyTheme.animate_panel_open(_panel)

func _input(event: InputEvent) -> void:
	if not is_active or _app_paused:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_hold_touch_ids[touch.index] = true
		else:
			_hold_touch_ids.erase(touch.index)
		_sync_hold_state()
		var vp_touch: Viewport = get_viewport()
		if vp_touch:
			vp_touch.set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.device == InputEvent.DEVICE_ID_EMULATION and not _hold_touch_ids.is_empty():
			return
		if not (mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]):
			_mouse_holding = mb.pressed
			_sync_hold_state()
			var vp_mb: Viewport = get_viewport()
			if vp_mb:
				vp_mb.set_input_as_handled()
		return
	if event.is_action("ui_accept"):
		if event is InputEventKey and (event as InputEventKey).echo:
			var vp_echo: Viewport = get_viewport()
			if vp_echo:
				vp_echo.set_input_as_handled()
			return
		if event.is_action_pressed("ui_accept", false):
			_key_holding = true
			_sync_hold_state()
		elif event.is_action_released("ui_accept"):
			_key_holding = false
			_sync_hold_state()
		var vp_key: Viewport = get_viewport()
		if vp_key:
			vp_key.set_input_as_handled()

func _is_blocked_by_other_modal() -> bool:
	if is_inside_tree() and get_tree() != null and get_tree().paused:
		return true
	var hud: Node = _find_hud()
	if hud != null:
		for pname in ["_pause_panel", "_bag_panel", "_craft_panel", "_catalog_panel", "_tree_panel", "_save_panel", "_elevator_panel", "_cooking_panel", "_house_modal", "_notice_board_panel", "_heart_event_panel", "_recap_panel", "_shipping_panel", "_festival_panel"]:
			var p: Variant = hud.get(pname)
			if p is Control and (p as Control).visible:
				return true
	return false

func _process(delta: float) -> void:
	if not is_active or _app_paused or _is_blocked_by_other_modal():
		return
	var dt: float = minf(delta, 0.05)

	# Bar physics
	bar_vel += (-bar_lift if _is_holding else bar_gravity) * dt
	bar_y = clampf(bar_y + bar_vel * dt, 0.0, track_height - bar_height)
	if bar_y == 0.0 or bar_y == track_height - bar_height:
		bar_vel = 0.0

	# Fish AI movement (scaled by fish rarity/tier)
	_elapsed_time += dt
	_fish_timer -= dt
	if _fish_timer <= 0.0:
		_fish_timer = randf_range(_fish_interval_min, _fish_interval_max)
		fish_target_y = randf_range(12.0, track_height - 12.0)
	fish_y = move_toward(fish_y, fish_target_y, _fish_speed * dt)

	# Overlap check
	if fish_y >= bar_y and fish_y <= bar_y + bar_height:
		_overlap_time += dt
		progress += 0.28 * dt
	else:
		progress -= 0.18 * dt
	progress = clampf(progress, 0.0, 1.0)

	if _catch_bar:
		_catch_bar.position.y = bar_y
	if _fish_icon:
		_fish_icon.position.y = clampf(fish_y - 11.0, 0.0, track_height - 22.0)
	if _progress_fill:
		_progress_fill.position.y = track_height * (1.0 - progress)
		_progress_fill.size.y = track_height * progress

	if progress >= 1.0:
		_finish(true)
	elif progress <= 0.0:
		_finish(false)

func _find_hud() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree and tree.current_scene:
		var scene_hud: Node = tree.current_scene.get_node_or_null("HUD")
		if scene_hud:
			return scene_hud
	var p: Node = get_parent()
	while p != null:
		var sibling_hud: Node = p.get_node_or_null("HUD")
		if sibling_hud:
			return sibling_hud
		p = p.get_parent()
	return null

func cancel_minigame() -> void:
	if not is_active:
		return
	is_active = false
	_app_paused = false
	_reset_hold_state()
	if _ui_root:
		_ui_root.visible = false
	var hud: Node = _find_hud()
	if hud and hud.has_method("_sync_pause_state"):
		hud._sync_pause_state()
	else:
		TimeManager.is_paused = false
	EventBus.toast_requested.emit("Memancing dibatalkan.")

func _finish(won: bool) -> void:
	is_active = false
	_app_paused = false
	_reset_hold_state()
	if _ui_root:
		_ui_root.visible = false
	var hud: Node = _find_hud()
	if hud and hud.has_method("_sync_pause_state"):
		hud._sync_pause_state()
	else:
		TimeManager.is_paused = false
	if won:
		var overlap_ratio: float = _overlap_time / maxf(0.001, _elapsed_time)
		last_catch_quality = compute_catch_quality(overlap_ratio, _elapsed_time)
		if InventoryManager.add_item(target_fish_id, 1, last_catch_quality):
			if InventoryManager.has_method("record_almanac"):
				InventoryManager.record_almanac(target_fish_id, 1)
			fish_caught.emit(target_fish_id)
			fish_caught_quality.emit(target_fish_id, last_catch_quality)
		else:
			EventBus.toast_requested.emit("Tas penuh! Ikan tidak muat.")
	else:
		last_catch_quality = 0
		fish_escaped.emit()

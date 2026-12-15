extends Node

signal fish_caught(fish_id: String)
signal fish_escaped()

@export var bar_gravity: float = 180.0
@export var bar_lift: float = 260.0
@export var bar_height: float = 60.0
@export var track_height: float = 220.0

var is_active: bool = false
var target_fish_id: String = "fish_carp"
var bar_y: float = 100.0
var bar_vel: float = 0.0
var fish_y: float = 100.0
var fish_target_y: float = 100.0
var progress: float = 0.35
var _is_holding: bool = false
var _fish_timer: float = 0.0
var _base_bar_height: float = 60.0

var _ui_root: Control
var _catch_bar: ColorRect
var _fish_icon: ColorRect
var _progress_fill: ColorRect

func _ready() -> void:
	_base_bar_height = bar_height
	_build_ui()

func _build_ui() -> void:
	var host: Node = get_parent() if get_parent() else self
	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.visible = false
	if host == self:
		host.add_child(_ui_root)
	else:
		host.add_child.call_deferred(_ui_root)

	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(150, 270)
	panel.offset_left = -75.0
	panel.offset_top = -135.0
	panel.offset_right = 75.0
	panel.offset_bottom = 135.0
	_ui_root.add_child(panel)

	var title := Label.new()
	title.text = "Tahan layar!"
	title.position = Vector2(10, 8)
	panel.add_child(title)

	var track := ColorRect.new()
	track.color = Color(0.12, 0.2, 0.32, 0.95)
	track.position = Vector2(28, 36)
	track.size = Vector2(34, track_height)
	panel.add_child(track)

	_catch_bar = ColorRect.new()
	_catch_bar.color = Color(0.25, 0.85, 0.4, 0.85)
	_catch_bar.position = Vector2(2, bar_y)
	_catch_bar.size = Vector2(30, bar_height)
	track.add_child(_catch_bar)

	_fish_icon = ColorRect.new()
	_fish_icon.color = Color(1.0, 0.75, 0.2, 1.0)
	_fish_icon.position = Vector2(9, fish_y - 6.0)
	_fish_icon.size = Vector2(16, 12)
	track.add_child(_fish_icon)

	var prog_bg := ColorRect.new()
	prog_bg.color = Color(0.15, 0.15, 0.18, 0.95)
	prog_bg.position = Vector2(82, 36)
	prog_bg.size = Vector2(16, track_height)
	panel.add_child(prog_bg)

	_progress_fill = ColorRect.new()
	_progress_fill.color = Color(0.3, 0.9, 0.55, 1.0)
	_progress_fill.position = Vector2(0, track_height * (1.0 - progress))
	_progress_fill.size = Vector2(16, track_height * progress)
	prog_bg.add_child(_progress_fill)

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
	var buff_bonus: float = 14.0 if InventoryManager.get_meta("active_buff", {}).get("type", "") == "fishing" else 0.0
	bar_height = _base_bar_height + extra_bar_height + buff_bonus
	is_active = true
	_is_holding = false
	bar_y = track_height * 0.5
	bar_vel = 0.0
	fish_y = track_height * 0.5
	fish_target_y = randf_range(16.0, track_height - 16.0)
	progress = 0.35
	TimeManager.is_paused = true
	if _catch_bar:
		_catch_bar.size.y = bar_height
	if _ui_root:
		_ui_root.visible = true

func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventScreenTouch:
		_is_holding = (event as InputEventScreenTouch).pressed
		var vp_touch: Viewport = get_viewport()
		if vp_touch:
			vp_touch.set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if not (mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]):
			_is_holding = mb.pressed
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
			_is_holding = true
		elif event.is_action_released("ui_accept"):
			_is_holding = false
		var vp_key: Viewport = get_viewport()
		if vp_key:
			vp_key.set_input_as_handled()

func _process(delta: float) -> void:
	if not is_active:
		return
	var dt: float = minf(delta, 0.05)

	# Bar physics
	bar_vel += (-bar_lift if _is_holding else bar_gravity) * dt
	bar_y = clampf(bar_y + bar_vel * dt, 0.0, track_height - bar_height)
	if bar_y == 0.0 or bar_y == track_height - bar_height:
		bar_vel = 0.0

	# Fish AI movement
	_fish_timer -= dt
	if _fish_timer <= 0.0:
		_fish_timer = randf_range(0.6, 1.5)
		fish_target_y = randf_range(12.0, track_height - 12.0)
	fish_y = move_toward(fish_y, fish_target_y, 75.0 * dt)

	# Overlap check
	if fish_y >= bar_y and fish_y <= bar_y + bar_height:
		progress += 0.28 * dt
	else:
		progress -= 0.18 * dt
	progress = clampf(progress, 0.0, 1.0)

	if _catch_bar:
		_catch_bar.position.y = bar_y
	if _fish_icon:
		_fish_icon.position.y = clampf(fish_y - 6.0, 0.0, track_height - 12.0)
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
	_is_holding = false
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
	_is_holding = false
	if _ui_root:
		_ui_root.visible = false
	var hud: Node = _find_hud()
	if hud and hud.has_method("_sync_pause_state"):
		hud._sync_pause_state()
	else:
		TimeManager.is_paused = false
	if won:
		if InventoryManager.add_item(target_fish_id, 1):
			if InventoryManager.has_method("record_almanac"):
				InventoryManager.record_almanac(target_fish_id, 1)
			fish_caught.emit(target_fish_id)
		else:
			EventBus.toast_requested.emit("Tas penuh! Ikan tidak muat.")
	else:
		fish_escaped.emit()

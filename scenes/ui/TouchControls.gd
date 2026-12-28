extends CanvasLayer

signal joystick_moved(vector: Vector2)

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const InteractionHandler = preload("res://scenes/main/InteractionHandler.gd")
const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

const JOYSTICK_DRAG_THRESHOLD: float = 8.0
const TAP_MAX_DRAG: float = 14.0

@export var max_radius: float = 42.0
@export var deadzone: float = 0.15

@onready var safe_area_ctrl: Control = $SafeArea
@onready var joystick_base: Control = $SafeArea/JoystickBase
@onready var joystick_knob: Control = $SafeArea/JoystickBase/Knob
@onready var action_btn: Button = $SafeArea/ActionButton

var _touch_index: int = -1
var _origin: Vector2 = Vector2.ZERO
var _touch_is_left_zone: bool = false
var _joystick_engaged: bool = false
var _touch_drag_dist: float = 0.0
var _mouse_pressed: bool = false
var _mouse_origin: Vector2 = Vector2.ZERO
var _action_held: bool = false
var _action_repeat_timer: float = 0.0
var _action_bounce_tween: Tween
var _label_flash_tween: Tween
var _safe_margins: Dictionary = { "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }

func _ready() -> void:
	CozyTheme.apply_to_control(safe_area_ctrl)
	joystick_base.visible = false
	if action_btn != null:
		action_btn.focus_mode = Control.FOCUS_NONE
	action_btn.button_down.connect(_on_action_button_down)
	action_btn.button_up.connect(_on_action_button_up)
	_apply_safe_area()
	if get_viewport() and not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)

func _apply_safe_area() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	apply_safe_area_margins(m)

func apply_safe_area_margins(m: Dictionary) -> void:
	_safe_margins = m
	if safe_area_ctrl == null:
		return
	safe_area_ctrl.offset_left = float(m.get("left", 0.0))
	safe_area_ctrl.offset_top = float(m.get("top", 0.0))
	safe_area_ctrl.offset_right = -float(m.get("right", 0.0))
	safe_area_ctrl.offset_bottom = -float(m.get("bottom", 0.0))

func _on_action_button_down() -> void:
	if is_ui_blocking_world():
		_action_held = false
		_action_repeat_timer = 0.0
		return
	_cancel_player_tap_move()
	_action_held = true
	_action_repeat_timer = 0.28
	_bounce_action_button()
	EventBus.action_button_pressed.emit()

func _on_action_button_up() -> void:
	_action_held = false
	_action_repeat_timer = 0.0

func _bounce_action_button() -> void:
	if not action_btn or not is_inside_tree():
		return
	if _action_bounce_tween and _action_bounce_tween.is_valid():
		_action_bounce_tween.kill()
	var btn_sz: Vector2 = action_btn.size if (action_btn.size.x > 0.0 and action_btn.size.y > 0.0) else action_btn.get_combined_minimum_size()
	action_btn.pivot_offset = btn_sz * 0.5
	action_btn.scale = Vector2.ONE
	_action_bounce_tween = create_tween()
	_action_bounce_tween.tween_property(action_btn, "scale", Vector2(0.94, 0.94), 0.06)
	_action_bounce_tween.tween_property(action_btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.5)
	if is_ui_blocking_world():
		if _touch_index != -1 or _joystick_engaged:
			_reset_joystick()
		_mouse_pressed = false
		_action_held = false
		_action_repeat_timer = 0.0
		return
	if not _action_held:
		return
	_action_repeat_timer -= dt
	if _action_repeat_timer <= 0.0:
		_action_repeat_timer = 0.22
		EventBus.action_button_pressed.emit()

func cancel_active_inputs() -> void:
	_reset_joystick()
	_mouse_pressed = false
	_action_held = false
	_action_repeat_timer = 0.0
	_cancel_player_tap_move()

func _find_main_scene() -> Node2D:
	var p: Node = get_parent()
	if p is Node2D and (p.get_node_or_null("Player") != null or p.get("player") != null):
		return p as Node2D
	if is_inside_tree() and get_tree() and get_tree().current_scene is Node2D:
		var cs: Node2D = get_tree().current_scene as Node2D
		if cs.get_node_or_null("Player") != null or cs.get("player") != null:
			return cs
	return null

func _find_sibling(node_name: String) -> Node:
	var p: Node = get_parent()
	if p:
		var direct: Node = p.get_node_or_null(node_name)
		if direct:
			return direct
	if is_inside_tree() and get_tree() and get_tree().current_scene:
		return get_tree().current_scene.get_node_or_null(node_name)
	return null

func _cancel_player_tap_move() -> void:
	var main_node := _find_main_scene()
	if main_node:
		var pl: Variant = main_node.get("player")
		if pl != null and pl.has_method("cancel_tap_move"):
			pl.cancel_tap_move()

func is_ui_blocking_world() -> bool:
	if TimeManager.is_paused:
		return true
	var hud_node: Node = _find_sibling("HUD")
	if hud_node and hud_node.has_method("is_modal_open") and hud_node.is_modal_open():
		return true
	var dlg_panel: Control = _find_sibling("DialogUI/Panel") as Control
	if dlg_panel != null and dlg_panel.visible:
		return true
	var shp_panel: Control = _find_sibling("ShopUI/Panel") as Control
	if shp_panel != null and shp_panel.visible:
		return true
	var fsh_logic: Node = _find_sibling("FishingMinigame/Logic")
	if fsh_logic != null and fsh_logic.get("is_active") == true:
		return true
	return false

func is_screen_pos_over_ui(screen_pos: Vector2) -> bool:
	if action_btn != null and action_btn.visible and action_btn.get_global_rect().has_point(screen_pos):
		return true
	if joystick_base != null and joystick_base.visible and joystick_base.get_global_rect().has_point(screen_pos):
		return true
	var hotbar: Node = _find_sibling("HotbarUI")
	if hotbar:
		var hb_ctrl: Control = hotbar.get_node_or_null("HotbarContainer") as Control
		if hb_ctrl != null and hb_ctrl.visible and hb_ctrl.get_global_rect().has_point(screen_pos):
			return true
	var hud_node: Node = _find_sibling("HUD")
	if hud_node and hud_node.has_method("get_interactive_controls"):
		var ctrls: Array = hud_node.get_interactive_controls()
		for c in ctrls:
			if c is Control:
				var ctrl := c as Control
				if ctrl.visible and ctrl.get_global_rect().has_point(screen_pos):
					return true
	for panel_path in ["DialogUI/Panel", "ShopUI/Panel"]:
		var p_ctrl: Control = _find_sibling(panel_path) as Control
		if p_ctrl != null and p_ctrl.visible and p_ctrl.get_global_rect().has_point(screen_pos):
			return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if is_ui_blocking_world():
		if _touch_index != -1 or _joystick_engaged:
			_reset_joystick()
		_mouse_pressed = false
		_action_held = false
		return
	if event.is_action_pressed("ui_accept"):
		_cancel_player_tap_move()
		EventBus.action_button_pressed.emit()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1:
			if is_screen_pos_over_ui(touch.position):
				return
			_touch_index = touch.index
			_origin = touch.position
			_touch_drag_dist = 0.0
			_joystick_engaged = false
			var vp_w: float = get_viewport().get_visible_rect().size.x if get_viewport() else 640.0
			var top_limit: float = 96.0 + float(_safe_margins.get("top", 0.0))
			_touch_is_left_zone = (touch.position.x < vp_w * 0.45 and touch.position.y >= top_limit)
		elif not touch.pressed and touch.index == _touch_index:
			var was_joystick: bool = _joystick_engaged
			var drag_dist: float = maxf(_touch_drag_dist, touch.position.distance_to(_origin))
			_reset_joystick()
			if not was_joystick and drag_dist <= TAP_MAX_DRAG and not is_screen_pos_over_ui(touch.position):
				_handle_world_tap(touch.position)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_touch_drag_dist = maxf(_touch_drag_dist, drag.position.distance_to(_origin))
			if _touch_is_left_zone:
				if not _joystick_engaged and _touch_drag_dist >= JOYSTICK_DRAG_THRESHOLD:
					_joystick_engaged = true
					joystick_base.global_position = _origin - (joystick_base.size * 0.5)
					joystick_base.visible = true
					_cancel_player_tap_move()
				if _joystick_engaged:
					_update_knob(drag.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or _touch_index != -1:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if not is_screen_pos_over_ui(mb.position):
					_mouse_pressed = true
					_mouse_origin = mb.position
			elif _mouse_pressed:
				_mouse_pressed = false
				if mb.position.distance_to(_mouse_origin) <= TAP_MAX_DRAG and not is_screen_pos_over_ui(mb.position):
					_handle_world_tap(mb.position)

func _handle_world_tap(screen_pos: Vector2) -> void:
	var main_node := _find_main_scene()
	if main_node == null:
		return
	var world_pos: Vector2 = main_node.get_canvas_transform().affine_inverse() * screen_pos
	InteractionHandler.handle_tile_tap(main_node, world_pos)

func _update_knob(pos: Vector2) -> void:
	var delta: Vector2 = pos - _origin
	var dist: float = min(delta.length(), max_radius)
	var dir: Vector2 = delta.normalized() if delta.length() > 0.0 else Vector2.ZERO
	joystick_knob.position = (joystick_base.size * 0.5) - (joystick_knob.size * 0.5) + (dir * dist)

	var strength: float = dist / max_radius
	if strength < deadzone:
		joystick_moved.emit(Vector2.ZERO)
	else:
		joystick_moved.emit(dir * strength)

func _reset_joystick() -> void:
	_touch_index = -1
	_touch_is_left_zone = false
	_joystick_engaged = false
	_touch_drag_dist = 0.0
	if joystick_base:
		joystick_base.visible = false
	joystick_moved.emit(Vector2.ZERO)

func set_action_label(text: String) -> void:
	if action_btn and action_btn.text != text:
		action_btn.text = text
		if is_inside_tree():
			if _label_flash_tween and _label_flash_tween.is_valid():
				_label_flash_tween.kill()
			action_btn.modulate = Color(1.0, 0.92, 0.55)
			_label_flash_tween = create_tween()
			_label_flash_tween.tween_property(action_btn, "modulate", Color.WHITE, 0.2)
			_bounce_action_button()

extends CanvasLayer

signal joystick_moved(vector: Vector2)

@export var max_radius: float = 42.0
@export var deadzone: float = 0.15

@onready var joystick_base: Control = $SafeArea/JoystickBase
@onready var joystick_knob: TextureRect = $SafeArea/JoystickBase/Knob
@onready var action_btn: Button = $SafeArea/ActionButton

var _touch_index: int = -1
var _origin: Vector2 = Vector2.ZERO
var _action_held: bool = false
var _action_repeat_timer: float = 0.0
var _action_bounce_tween: Tween

func _ready() -> void:
	joystick_base.visible = false
	action_btn.button_down.connect(_on_action_button_down)
	action_btn.button_up.connect(_on_action_button_up)

func _on_action_button_down() -> void:
	if TimeManager.is_paused:
		_action_held = false
		_action_repeat_timer = 0.0
		return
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
	action_btn.pivot_offset = action_btn.get_combined_minimum_size() * 0.5
	action_btn.scale = Vector2.ONE
	_action_bounce_tween = create_tween()
	_action_bounce_tween.tween_property(action_btn, "scale", Vector2(0.94, 0.94), 0.06)
	_action_bounce_tween.tween_property(action_btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if TimeManager.is_paused:
		if _touch_index != -1:
			_reset_joystick()
		_action_held = false
		_action_repeat_timer = 0.0
		return
	if not _action_held:
		return
	_action_repeat_timer -= delta
	if _action_repeat_timer <= 0.0:
		_action_repeat_timer = 0.22
		EventBus.action_button_pressed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if TimeManager.is_paused:
		if _touch_index != -1:
			_reset_joystick()
		_action_held = false
		return
	if event.is_action_pressed("ui_accept"):
		EventBus.action_button_pressed.emit()
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			# Left half of screen (below top HUD bar) = floating joystick
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.45 and event.position.y >= 96.0:
				_touch_index = event.index
				_origin = event.position
				joystick_base.global_position = _origin - (joystick_base.size * 0.5)
				joystick_base.visible = true
				_update_knob(event.position)
		elif not event.pressed and event.index == _touch_index:
			_reset_joystick()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_knob(event.position)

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
	joystick_base.visible = false
	joystick_moved.emit(Vector2.ZERO)

func set_action_label(text: String) -> void:
	if action_btn and action_btn.text != text:
		action_btn.text = text
		if is_inside_tree():
			action_btn.modulate = Color(1.0, 0.92, 0.55)
			var tw := create_tween()
			tw.tween_property(action_btn, "modulate", Color.WHITE, 0.2)
			_bounce_action_button()

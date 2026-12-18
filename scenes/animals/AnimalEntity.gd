extends Node2D

const SHEET_PATH: String = "res://assets/sprites/animals_and_decor.png"

var animal_index: int = 0
var animal_type: String = "chicken"
var pasture_bounds: Rect2 = Rect2(-152, -72, 80, 44)
var move_speed: float = 14.0

var _sprite: Sprite2D
var _shadow: Sprite2D
var _mood_bubble: Sprite2D
var _sheet_tex: Texture2D
var _state: String = "idle"
var _state_timer: float = 2.0
var _wander_dir: Vector2 = Vector2.ZERO
var _anim_accum: float = 0.0
var _anim_frame: int = 0
var current_mood: String = ""

func _ready() -> void:
	_sheet_tex = load(SHEET_PATH) as Texture2D
	_shadow = Sprite2D.new()
	_shadow.texture = _sheet_tex
	_shadow.region_enabled = true
	_shadow.region_rect = Rect2(96, 32, 16, 16)
	_shadow.position = Vector2(0, 4)
	_shadow.z_index = -1
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.texture = _sheet_tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.region_enabled = true
	_sprite.position = Vector2(0, -4)
	add_child(_sprite)

	_mood_bubble = Sprite2D.new()
	_mood_bubble.name = "MoodBubble"
	_mood_bubble.texture = _sheet_tex
	_mood_bubble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mood_bubble.region_enabled = true
	_mood_bubble.region_rect = Rect2(112, 64, 16, 16)
	_mood_bubble.position = Vector2(0, -17)
	_mood_bubble.z_index = 15
	_mood_bubble.visible = false
	add_child(_mood_bubble)

	_state_timer = randf_range(1.5, 4.0)
	_update_frame()

func setup(idx: int, a_type: String, bounds: Rect2) -> void:
	animal_index = idx
	animal_type = a_type
	pasture_bounds = bounds
	position = Vector2(
		randf_range(bounds.position.x + 6.0, bounds.end.x - 6.0),
		randf_range(bounds.position.y + 6.0, bounds.end.y - 6.0)
	)
	_update_frame()

func _process(delta: float) -> void:
	if TimeManager.is_paused:
		return
	var dt: float = minf(delta, 0.05)
	_state_timer -= dt
	if _state_timer <= 0.0:
		if _state == "idle":
			_state = "wander"
			_state_timer = randf_range(2.0, 4.0)
			var angle: float = randf_range(0.0, TAU)
			_wander_dir = Vector2(cos(angle), sin(angle)).normalized()
			if _sprite and absf(_wander_dir.x) > 0.1:
				_sprite.flip_h = _wander_dir.x < 0.0
		else:
			_state = "idle"
			_state_timer = randf_range(2.0, 5.0)
			_wander_dir = Vector2.ZERO
			_anim_frame = 0
			_update_frame()

	if _state == "wander":
		var next_pos: Vector2 = position + _wander_dir * move_speed * dt
		if not pasture_bounds.has_point(next_pos):
			next_pos.x = clampf(next_pos.x, pasture_bounds.position.x + 4.0, pasture_bounds.end.x - 4.0)
			next_pos.y = clampf(next_pos.y, pasture_bounds.position.y + 4.0, pasture_bounds.end.y - 4.0)
			_wander_dir = -_wander_dir
			if _sprite and absf(_wander_dir.x) > 0.1:
				_sprite.flip_h = _wander_dir.x < 0.0
		position = next_pos
		_anim_accum += dt
		if _anim_accum >= 0.25:
			_anim_accum = 0.0
			_anim_frame = (_anim_frame + 1) % 3
			_update_frame()
	elif animal_type == "slime":
		_anim_accum += dt
		if _anim_accum >= 0.28:
			_anim_accum = 0.0
			_anim_frame = (_anim_frame + 1) % 3
			_update_frame()

static func get_sprite_region(a_type: String, frame: int) -> Rect2:
	var f: int = clampi(frame, 0, 2)
	match a_type:
		"spirit_fox":
			return Rect2(f * 16, 64, 16, 16)
		"slime":
			return Rect2((3 + f) * 16, 64, 16, 16)
		"cow":
			return Rect2((3 + f) * 16, 0, 16, 16)
		_:
			return Rect2(f * 16, 0, 16, 16)

func _update_frame() -> void:
	if _sprite == null:
		return
	var f: int = _anim_frame if (_state == "wander" or animal_type == "slime") else 0
	_sprite.region_rect = get_sprite_region(animal_type, f)
	_sprite.modulate = Color.WHITE

func set_mood(mood: String) -> void:
	current_mood = mood
	if _mood_bubble == null:
		return
	match mood:
		"hungry":
			_mood_bubble.region_rect = Rect2(96, 64, 16, 16)
			_mood_bubble.visible = true
		"pet", "needs_petting":
			_mood_bubble.region_rect = Rect2(112, 64, 16, 16)
			_mood_bubble.visible = true
		"produce", "ready":
			_mood_bubble.region_rect = Rect2(0, 80, 16, 16)
			_mood_bubble.visible = true
		_:
			_mood_bubble.visible = false

func show_heart_popup() -> void:
	if _sheet_tex == null or not is_inside_tree():
		return
	var heart := Sprite2D.new()
	heart.texture = _sheet_tex
	heart.region_enabled = true
	heart.region_rect = Rect2(96, 0, 16, 16)
	heart.position = Vector2(0, -14)
	heart.z_index = 20
	add_child(heart)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(heart, "position", Vector2(0, -26), 0.75)
	tw.tween_property(heart, "modulate:a", 0.0, 0.75)
	tw.chain().tween_callback(heart.queue_free)

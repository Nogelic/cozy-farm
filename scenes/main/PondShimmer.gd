extends Sprite2D

var _t: float = 0.0
var _base_scale: Vector2 = Vector2.ONE

func _ready() -> void:
	_base_scale = scale

func _process(delta: float) -> void:
	_t += delta * 2.2
	var wave: float = sin(_t)
	self_modulate = Color(0.94 + wave * 0.06, 0.97 + wave * 0.03, 1.0, 1.0)
	scale = _base_scale * Vector2(1.0 + wave * 0.015, 1.0 - wave * 0.015)
